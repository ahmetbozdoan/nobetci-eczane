import MapKit
import UIKit

/// Haritada görünmesi istenen yer. Harita boy değiştirince (panel açılınca, ekran dönünce) yeniden kurulur;
/// kişi haritayı oynatınca bırakılır.
enum Odak: Equatable {
    /// Başvuru noktası ortada, en yakın eczaneler kadrajda.
    case cevre(Konum, igne: Bool)
    /// Bütün noktalar kadrajda.
    case alan([Konum], enCok: Double)
    /// Seçili eczanenin etiketi kadrajda.
    case secili
}

final class IsaretNotu: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let tur: EtiketTuru
    /// Ekran okuyucunun söyleyeceği; nil ise işaret okunmaz.
    let okunur: String?

    init(_ k: Konum, _ tur: EtiketTuru, okunur: String?) {
        coordinate = CLLocationCoordinate2D(latitude: k.enlem, longitude: k.boylam)
        self.tur = tur
        self.okunur = okunur
        super.init()
    }
}

/// Eczanelerin haritası (Apple Haritalar). Tek harita vardır; ana ekrandan büyük haritaya geçerken yeniden yüklenmez, yalnız boyu değişir.
/// Etiket yerleşimi `haritaDuzeni` ile burada hesaplanır; MapKit'in kendi kümelemesi noktaları gizlediğinden kullanılmaz.
@MainActor
final class EczaneHaritasi: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
    /// Eczaneye dokunuldu.
    var dokunuldu: (Eczane) -> Void = { _ in }
    var bosaDokunuldu: () -> Void = {}
    /// Harita durdu: görünen alan değişmiş olabilir.
    var durdu: () -> Void = {}
    /// Kişi haritayı oynattı ya da seçtiği eczane için harita kaydı: artık başvuru noktasının çevresi görünmüyor olabilir.
    var ayrildi: () -> Void = {}
    /// Harita parçalarının durumu değişmiş olabilir, bkz. `karoVar`.
    var karoDegisti: () -> Void = {}

    let gorunum = UIView()
    private let harita = MKMapView()
    private let etiket = Etiket()

    private var bosluk = UIEdgeInsets.zero
    /// Haritanın üstünde duran ve hapın altına girmemesi gereken düğmeler.
    private var engel: Oran?

    private var acik: [Yakin] = []
    private var sonra: [Yakin] = []
    private var cevredekiler: [Yakin] = []
    private var ben: Konum?
    private var igne: Konum?
    private var secili: Eczane?
    /// Kimi etikette araçla km varken kuş uçuşu olan "~5,2" diye yazılır.
    private var karisik = false
    /// Kadraj kurulurken en yakın eczanenin hapı için seçilen yan.
    private var enYakinYon: (eczane: Eczane, yon: Yon)?

    private var odak: Odak?
    /// Süren geçişin varacağı yer; art arda gelen istekler birbirini bozmasın diye esas alınır.
    private var hedef: Kamera?
    private var isaretler: [String: IsaretNotu] = [:]
    /// Dokunma için: haritadaki eczaneler ve kümeler.
    private var dokunulacak: [(konum: Konum, kutu: Oran, bulunan: Bulunan)] = []

    private(set) var karoVar = false

    private enum Bulunan {
        case eczane(Eczane)
        case kume(Konum, Kutu)
    }

    override init() {
        super.init()
        gorunum.backgroundColor = Renk.haritaZemini
        gorunum.clipsToBounds = true
        gorunum.addSubview(harita)

        // Öbür eczaneler haritada görünmesin: nöbetçi sanılır.
        let ayar = MKStandardMapConfiguration(elevationStyle: .flat)
        ayar.pointOfInterestFilter = .excludingAll
        harita.preferredConfiguration = ayar
        harita.isRotateEnabled = false
        harita.isPitchEnabled = false
        harita.showsCompass = false
        harita.showsScale = false
        // Kadraj hesabı haritanın tamamına göredir; MapKit kendi payını eklemesin.
        harita.insetsLayoutMarginsFromSafeArea = false
        harita.preservesSuperviewLayoutMargins = false
        harita.layoutMargins = .zero
        harita.delegate = self
        hareketleriKur()
    }

    // --- Pencere ---

    /// Haritanın ekrandaki boyu ve kenarlarındaki düğmelerin payı.
    func pencereVer(_ boyut: CGSize, bosluk: UIEdgeInsets, engel: Oran?) {
        guard boyut.width > 0, boyut.height > 0 else { return }
        let boyDegisti = harita.bounds.size != boyut
        guard boyDegisti || self.bosluk != bosluk || self.engel != engel else { return }
        let eski = kamera()
        self.bosluk = bosluk
        self.engel = engel
        guard boyDegisti else {
            if odak != nil { odagiUygula(canlandir: false) }
            return
        }
        hedef = nil
        harita.frame = CGRect(origin: .zero, size: boyut)
        harita.layoutIfNeeded()
        // Ortadaki yer yeni boyda da ortada kalır, sonra varsa istenen yer kadraja alınır.
        if let k = eski { yaz(k, canlandir: false) }
        if odak != nil { odagiUygula(canlandir: false) }
        yerlestir()
        durduBildir()
    }

    var etkin: Bool {
        get { harita.isUserInteractionEnabled }
        set { harita.isUserInteractionEnabled = newValue }
    }

    // --- İçerik ---

    /// `cevredekiler`: kişiye cevap olarak verilenler; ilki haritada öne çıkar.
    func ciz(acik: [Yakin], sonra: [Yakin], cevredekiler: [Yakin], ben: Konum?, igne: Konum?, secili: Eczane?) {
        if self.acik == acik && self.sonra == sonra && self.cevredekiler == cevredekiler && self.ben == ben && self.igne == igne && self.secili == secili { return }
        self.acik = acik
        self.sonra = sonra
        self.cevredekiler = cevredekiler
        self.ben = ben
        self.igne = igne
        self.secili = secili
        karisik = (acik + sonra).contains { $0.yol != nil }
        yerlestir()
    }

    private func kmYazisi(_ y: Yakin) -> String? {
        guard let km = y.gosterilen else { return nil }
        return (karisik && y.yol == nil ? "~" : "") + Yazi.km(km)
    }

    private func hapYazisi(_ y: Yakin) -> String {
        if let km = kmYazisi(y) { return km + " km" }
        let ad = Yazi.kisaAd(y.eczane)
        return ad.count > 18 ? ad.prefix(17).trimmingCharacters(in: .whitespaces) + "…" : ad
    }

    private func yon(_ e: Eczane, _ k: Konum) -> Yon {
        if let y = enYakinYon, y.eczane == e { return y.yon }
        guard let b = igne ?? ben else { return .ust }
        return yonler(k.boylam - b.boylam, b.enlem - k.enlem, igne: igne != nil).first ?? .ust
    }

    private func bul(_ e: Eczane?) -> Yakin? {
        guard let e = e else { return nil }
        return acik.first { $0.eczane == e } ?? sonra.first { $0.eczane == e }
    }

    /// Öne çıkanlar: en yakın eczane ve seçili eczane; seçili en üstte. Km bilinmiyorsa "en yakın" da yoktur.
    private func onde() -> [Yakin] {
        var l: [Yakin] = []
        let sec = bul(secili)
        if let y = bul(cevredekiler.first?.eczane), y.km != nil, y.eczane.konum != nil, y != sec { l.append(y) }
        if let s = sec, s.eczane.konum != nil { l.append(s) }
        return l
    }

    /// İşaretleri şimdiki kameraya göre yeniden yerleştirir. Değişmeyen işarete dokunulmaz, harita titremez.
    private func yerlestir() {
        guard let k = kamera() else { return }
        let en = Double(harita.bounds.width)
        let boy = Double(harita.bounds.height)
        let tam = Pencere(en, boy, 0, 0, en, boy)
        var yeni: [String: IsaretNotu] = [:]
        var dokunma: [(konum: Konum, kutu: Oran, bulunan: Bulunan)] = []
        var dolu: [Oran] = []

        func ekle(_ yer: Konum, _ tur: EtiketTuru, _ okunur: String?) {
            let anahtar = "\(tur)|\(yer.enlem)|\(yer.boylam)|\(okunur ?? "")"
            yeni[anahtar] = isaretler[anahtar] ?? IsaretNotu(yer, tur, okunur: okunur)
        }
        func okunur(_ y: Yakin) -> String { [y.eczane.ad, Yazilar.okunur(y)].compactMap { $0 }.joined(separator: ", ") }

        if let b = ben { ekle(b, .ben, nil) }
        if let i = igne {
            ekle(i, .igne, nil)
            let n = tam.nokta(k, i)
            dolu.append(Oran(-18, -42, 18, 2).kaydir(n.x, n.y))
        }
        let one = onde()
        var ondekiler: [(konum: Konum, kutu: Oran, bulunan: Bulunan)] = []
        for y in one {
            guard let yer = y.eczane.konum else { continue }
            let buyuk = y.eczane == secili
            let yazi = hapYazisi(y)
            let yan = yon(y.eczane, yer)
            let kutu = Etiket.olcu(yazi, buyuk).yer(yan)
            let n = tam.nokta(k, yer)
            dolu.append(kutu.kaydir(n.x, n.y))
            ekle(yer, .one(yazi: yazi, buyuk: buyuk, acik: acik.contains(y), yon: yan), okunur(y))
            ondekiler.append((konum: yer, kutu: kutu, bulunan: .eczane(y.eczane)))
        }

        var noktalar: [DuzenNoktasi] = []
        for (i, y) in acik.enumerated() {
            guard let yer = y.eczane.konum, !one.contains(y) else { continue }
            noktalar.append(DuzenNoktasi(no: i, konum: yer, yazi: kmYazisi(y)))
        }
        let nokta = Oran(-24, -24, 24, 24)
        for i in haritaDuzeni(noktalar, kamera: k, en: en, boy: boy, dolu: dolu) {
            switch i {
            case .nokta(let no):
                guard let yer = acik[no].eczane.konum else { continue }
                ekle(yer, .nokta, okunur(acik[no]))
                dokunma.append((konum: yer, kutu: nokta, bulunan: .eczane(acik[no].eczane)))
            case .hap(let no, let yazi):
                guard let yer = acik[no].eczane.konum else { continue }
                ekle(yer, .hap(yazi), okunur(acik[no]))
                dokunma.append((konum: yer, kutu: Oran(-26, -24, 26, 24), bulunan: .eczane(acik[no].eczane)))
            case .kume(let merkez, let adet, let kutu):
                ekle(merkez, .kume(adet), "\(adet) eczane")
                dokunma.append((konum: merkez, kutu: Oran(-kumeEni(adet) / 2, -24, kumeEni(adet) / 2, 24), bulunan: .kume(merkez, kutu)))
            }
        }
        for y in sonra where !one.contains(y) {
            guard let yer = y.eczane.konum else { continue }
            ekle(yer, .sonra, okunur(y))
            dokunma.append((konum: yer, kutu: nokta, bulunan: .eczane(y.eczane)))
        }

        let giden = isaretler.filter { yeni[$0.key] == nil }.map { $0.value }
        let gelen = yeni.filter { isaretler[$0.key] == nil }.map { $0.value }
        isaretler = yeni
        dokunulacak = Array(ondekiler.reversed()) + dokunma
        ondekiSayisi = ondekiler.count
        if !giden.isEmpty { harita.removeAnnotations(giden) }
        if !gelen.isEmpty { harita.addAnnotations(gelen) }
    }

    /// `dokunulacak`ın başındaki öne çıkan eczanelerin sayısı.
    private var ondekiSayisi = 0

    // --- Dokunma ---

    private func hareketleriKur() {
        let cift = UITapGestureRecognizer(target: self, action: #selector(oynatildi(_:)))
        cift.numberOfTapsRequired = 2
        let ikiParmak = UITapGestureRecognizer(target: self, action: #selector(oynatildi(_:)))
        ikiParmak.numberOfTouchesRequired = 2
        let tek = UITapGestureRecognizer(target: self, action: #selector(tekDokunus(_:)))
        tek.require(toFail: cift)
        let surukle = UIPanGestureRecognizer(target: self, action: #selector(oynatildi(_:)))
        let sikistir = UIPinchGestureRecognizer(target: self, action: #selector(oynatildi(_:)))
        let hepsi: [UIGestureRecognizer] = [cift, ikiParmak, tek, surukle, sikistir]
        for g in hepsi {
            g.delegate = self
            g.cancelsTouchesInView = false
            harita.addGestureRecognizer(g)
        }
    }

    /// Haritanın kendi hareketleri de çalışsın; bunlar yalnız haber verir.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

    @objc private func oynatildi(_ g: UIGestureRecognizer) {
        // Dokunma .ended ile, sürükleme ve sıkıştırma .began ile başlar.
        let basladi = g is UITapGestureRecognizer ? g.state == .ended : g.state == .began
        if basladi { odagiBirak() }
    }

    private func odagiBirak() {
        odak = nil
        hedef = nil
        ayrildi()
    }

    @objc private func tekDokunus(_ g: UITapGestureRecognizer) {
        guard g.state == .ended else { return }
        switch bulunan(g.location(in: harita)) {
        case .some(.eczane(let e)): dokunuldu(e)
        case .some(.kume(let merkez, let kutu)): kumeyiAc(merkez, kutu)
        case nil: bosaDokunuldu()
        }
    }

    private func kumeyiAc(_ merkez: Konum, _ kutu: Kutu) {
        guard let k = kamera() else { return }
        let koseler = [Konum(enlem: kutu.guney, boylam: kutu.bati), Konum(enlem: kutu.kuzey, boylam: kutu.dogu)]
        let sigan = kadraj().sigdir(koseler)?.zoom ?? k.zoom
        odagiBirak()
        oynat(cerceve(.zero).ortala(kutu.orta, min(18, max(sigan, k.zoom + 1))), canlandir: true)
    }

    /// Ana ekrandaki küçük haritada dokunulan eczane; nokta haritanın sol üstüne göre.
    func eczaneBul(_ p: CGPoint) -> Eczane? {
        if case .some(.eczane(let e)) = bulunan(p) { return e }
        return nil
    }

    /// Önce öndeki hapların kendisine, sonra dokunulan yere en yakın işarete bakılır. Dokunma alanı en az 48 noktadır.
    private func bulunan(_ p: CGPoint) -> Bulunan? {
        guard let k = kamera() else { return nil }
        let tam = cerceve(.zero)
        var enIyi: Bulunan?
        var enAz = Double.greatestFiniteMagnitude
        for (i, d) in dokunulacak.enumerated() {
            let n = tam.nokta(k, d.konum)
            let x = Double(p.x) - n.x
            let y = Double(p.y) - n.y
            if i < ondekiSayisi && d.kutu.icinde(x, y) { return d.bulunan }
            let icinde = d.kutu.icinde(x, y) || (abs(x) <= 24 && abs(y) <= 24)
            if icinde && hypot(x, y) < enAz { enAz = hypot(x, y); enIyi = d.bulunan }
        }
        return enIyi
    }

    // --- Kamera ---

    private func cerceve(_ b: UIEdgeInsets) -> Pencere {
        let en = Double(harita.bounds.width)
        let boy = Double(harita.bounds.height)
        return Pencere(en, boy, Double(b.left), Double(b.top), en - Double(b.right), boy - Double(b.bottom))
    }

    /// Etiketlerin yarısı kadar içeriden.
    private func kadraj() -> Pencere {
        var p = cerceve(bosluk)
        p.sol += 40; p.sag -= 40; p.ust += 22; p.alt -= 22
        return p
    }

    private func kamera() -> Kamera? {
        if let h = hedef { return h }
        let r = harita.visibleMapRect
        guard harita.bounds.width > 0, harita.bounds.height > 0, r.size.width > 0 else { return nil }
        let orta = MKMapPoint(x: r.midX, y: r.midY).coordinate
        let zoom = log2(Double(harita.bounds.width) * MKMapSize.world.width / r.size.width / Pencere.KARO)
        return Kamera(merkez: Konum(enlem: orta.latitude, boylam: orta.longitude), zoom: zoom)
    }

    private func yaz(_ k: Kamera, canlandir: Bool) {
        let olcek = MKMapSize.world.width / (Pencere.KARO * pow(2, k.zoom))
        let en = Double(harita.bounds.width) * olcek
        let boy = Double(harita.bounds.height) * olcek
        let m = MKMapPoint(CLLocationCoordinate2D(latitude: k.merkez.enlem, longitude: k.merkez.boylam))
        harita.setVisibleMapRect(MKMapRect(x: m.x - en / 2, y: m.y - boy / 2, width: en, height: boy), animated: canlandir)
    }

    private func oynat(_ k: Kamera, canlandir: Bool) {
        guard let simdiki = kamera() else { return }
        // Uzak yere uçulmaz: aradaki yerlerin parçaları boşuna iner, ekran da o sürede boş kalır.
        let uzak = uzaklik(k.merkez, simdiki.merkez) > 60 || abs(k.zoom - simdiki.zoom) > 5
        let canli = canlandir && !uzak && !UIAccessibility.isReduceMotionEnabled
        hedef = canli ? k : nil
        yaz(k, canlandir: canli)
        yerlestir()
        if !canli { durduBildir() }
    }

    /// İstenen yeri kadraja alır. Harita daha yerleşmediyse yerleşince yapılır.
    func odaklan(_ o: Odak, canlandir: Bool) {
        odak = o
        odagiUygula(canlandir: canlandir)
    }

    private func odagiUygula(canlandir: Bool) {
        guard let o = odak, harita.bounds.width > 0 else { return }
        switch o {
        case .cevre(let orta, let igne):
            let l = Array(cevredekiler.filter { $0.eczane.konum != nil }.prefix(3))
            let hap = l.first.map { Etiket.olcu(hapYazisi($0), false) } ?? Hap(en: 0, boy: 0)
            let c = cerceve(bosluk).cevre(orta, l.compactMap { $0.eczane.konum }, igne: igne, hap: hap, engel: engel)
            enYakinYon = l.first.map { (eczane: $0.eczane, yon: c.yon) }
            oynat(c.kamera, canlandir: canlandir)
        case .alan(let noktalar, let enCok):
            if let k = kadraj().sigdir(noktalar, enCok: enCok) { oynat(k, canlandir: canlandir) }
        case .secili:
            seciliyiGoster(canlandir: canlandir)
        }
    }

    /// Etiket kadraja girsin; zaten görünüyorsa harita yerinde kalır.
    private func seciliyiGoster(canlandir: Bool) {
        guard let y = bul(secili), let yer = y.eczane.konum, let k = kamera() else { return }
        let h = Etiket.olcu(hapYazisi(y), true).yer(yon(y.eczane, yer))
        var p = cerceve(bosluk)
        let n = p.nokta(k, yer)
        let kutu = h.kaydir(n.x, n.y)
        let icinde = kutu.sol >= p.sol && kutu.sag <= p.sag && kutu.ust >= p.ust && kutu.alt <= p.alt
        if let e = engel, kutu.kesisir(e) {} else if icinde { return }
        // Noktası ve hapı birlikte ortalanır.
        let x = (h.sol + h.sag) / 2
        let d = (h.ust + h.alt) / 2
        p.sol -= x; p.sag -= x; p.ust -= d; p.alt -= d
        ayrildi()
        oynat(p.ortala(yer, min(16, max(12.5, k.zoom))), canlandir: canlandir)
    }

    func yaklas(_ fark: Double) {
        guard let k = kamera() else { return }
        odagiBirak()
        oynat(Kamera(merkez: k.merkez, zoom: min(18, max(4, k.zoom + fark))), canlandir: true)
    }

    /// Görünen alan ve ortası; harita hazır değilse nil. Üstteki arama alanının altında kalan yer sayılmaz.
    func alan() -> (kutu: Kutu, orta: Konum)? {
        guard let k = kamera() else { return nil }
        let p = cerceve(UIEdgeInsets(top: bosluk.top, left: 0, bottom: 0, right: 0))
        return (p.gorunen(k), p.orta(k))
    }

    /// Haber hep sonradan verilir: harita ekranın çizimi sırasında da durabilir.
    private func durduBildir() { DispatchQueue.main.async { self.durdu() } }

    // --- MKMapViewDelegate ---

    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        hedef = nil
        DispatchQueue.main.async {
            self.yerlestir()
            self.durdu()
        }
    }

    func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
        karoVar = true
        karoDegisti()
    }

    func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) {
        karoVar = false
        karoDegisti()
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let i = annotation as? IsaretNotu else { return nil }
        let v = mapView.dequeueReusableAnnotationView(withIdentifier: "isaret") ?? MKAnnotationView(annotation: i, reuseIdentifier: "isaret")
        v.annotation = i
        let g = etiket.gorsel(i.tur)
        v.image = g.resim
        v.centerOffset = g.kayma
        // Dokunmayı harita değil, buradaki kod karşılar. Hiçbir işaret kendiliğinden gizlenmez.
        v.isEnabled = false
        v.canShowCallout = false
        v.displayPriority = .required
        v.zPriority = MKAnnotationViewZPriority(rawValue: EczaneHaritasi.sira(i.tur))
        v.isAccessibilityElement = i.okunur != nil
        v.accessibilityLabel = i.okunur
        v.accessibilityTraits = .button
        return v
    }

    private static func sira(_ t: EtiketTuru) -> Float {
        switch t {
        case .sonra: return 100
        case .nokta: return 200
        case .ben: return 300
        case .hap: return 400
        case .kume: return 500
        case .igne: return 600
        case .one(_, let buyuk, _, _): return buyuk ? 800 : 700
        }
    }
}
