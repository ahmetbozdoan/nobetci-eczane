import Combine
import MapKit
import UIKit

private let E_DEVLET = "https://www.turkiye.gov.tr/saglik-titck-nobetci-eczane-sorgulama"
let GIZLILIK = "https://pofitostudio.com/nobetci-eczane/gizlilik.html"
let OSM_LISANSI = "https://www.openstreetmap.org/copyright"

private let EN_COK = 30
private let ESKIME: TimeInterval = 10 * 60
/// Kişi bundan çok yer değiştirdiyse büyük harita artık onun çevresini göstermiyordur.
private let YER_DEGISTI_KM = 0.2
/// Dokunuş parmak kalktıktan biraz sonra bildirilir; o arada da sıra değişmez.
private let DOKUNMA_PAYI = 0.15
/// Yollar bu kadarlık bölümler halinde sorulur; seçilen eczane uzun bir sıranın bitmesini beklemez.
private let YOL_BOLUMU = 10
private let TURKIYE = [Konum(enlem: 36.0, boylam: 26.0), Konum(enlem: 42.1, boylam: 44.8)]

/// Yer listesi, ilk kullanımda arka iş parçacığında açılır ve orada kalır.
final class YerKaynagi {
    private let kuyruk = DispatchQueue(label: "yerler", qos: .userInitiated)
    private var hazir: Yerler?

    /// `hesapla` arka iş parçacığında, `sonra` ana iş parçacığında çalışır. Liste açılamazsa `hesapla`ya nil gelir.
    func iste<T>(_ hesapla: @escaping @Sendable (Yerler?) -> T, _ sonra: @escaping (T) -> Void) {
        kuyruk.async {
            if self.hazir == nil { self.hazir = try? Yerler.paketten() }
            let t = hesapla(self.hazir)
            DispatchQueue.main.async { sonra(t) }
        }
    }
}

/// Arama ekranının açılış bilgisi.
struct AramaIstegi: Identifiable {
    let id = UUID()
    let yakin: Konum?
    let sonYerler: [Yer]
    let nobetciler: [Eczane]
    /// İl olduğu gibi seçilebilir mi? Ana ekran için yalnız ilçe ya da mahalle seçilir.
    let ilSecilir: Bool
    let yazarak: Bool
    var metin = ""
}

/// Seçili eczanenin panelinde yazanlar.
struct SeciliBilgi: Equatable {
    let yakin: Yakin
    let guncel: String
}

/// Uygulamanın durumu; Android'deki AnaEkran'ın karşılığı. Ekranlar buradan çizilir, `ciz` hepsini yeniden hesaplar.
@MainActor
final class Model: ObservableObject {
    enum KonumHali { case yok, araniyor, bulundu, bulunamadi }

    // --- Ekranların okuduğu ---
    @Published private(set) var icerik = AnaIcerik.mesaj(baslik: Yazilar.listeAliniyor, metin: nil, dugmeler: [])
    /// Ana ekranın altındaki düğmeler görünür mü?
    @Published private(set) var digerVar = false
    /// Ana ekranda konum yerine kullanılan yer; varsa değiştirilebilir.
    @Published private(set) var yerAdi: String?
    /// Büyük harita açılabilir mi?
    @Published private(set) var buyur = true
    @Published private(set) var simdi = Date()
    @Published private(set) var kesifte = false
    @Published private(set) var hal = PanelHali.gorunenler
    @Published private(set) var panel = PanelListesi()
    /// Listede bakılan alan değil, başvuru noktasına en yakın 30 eczane duruyor.
    @Published private(set) var otuz = false
    @Published private(set) var seciliBilgi: SeciliBilgi?
    @Published private(set) var gezilenAdi: String?
    /// "Konumuma dön" düğmesinin yazısı; düğme gizliyse nil.
    @Published private(set) var donYazisi: String?
    @Published private(set) var haritaMesaji = false
    @Published private(set) var arama: AramaIstegi?
    @Published private(set) var hakkindaAcik = false
    @Published private(set) var aracla: Bool
    @Published var uygulamaYok = false

    let harita = EczaneHaritasi()
    let yerler = YerKaynagi()

    private let depo: ListeDeposu
    private let tercihler: Tercihler
    private let konumBulucu: KonumBulucu
    private let yolSoran: YolSoran
    private let ag = AgDinleyici()
    private let listeIsi = DispatchQueue(label: "liste", qos: .userInitiated)

    // --- Durum ---
    private var liste = ListeDurumu.yukleniyor
    private var yenileniyor = false
    private var konum: Konum?
    private var konumHali = KonumHali.yok
    private var izinKapali = false
    /// `ilYeri` için hesaplanan il. Yalnız yakında açık eczane yoksa gerekir.
    private var ilKodu: String?
    private var ilYeri: Konum?
    /// Büyük haritada aranıp seçilen yer. Ana ekrana dönünce biter.
    private var gezilen: Yer?
    private var secili: Eczane?
    private var seciliOncesi = PanelHali.gorunenler
    /// Büyük harita başvuru noktasının çevresinden ayrıldı.
    private var ayrildi = false
    private var acik: [Yakin] = []
    private var sonra: [Yakin] = []
    /// Başvuru noktası için verilen cevap: açık olanlar, yoksa başlayacaklar; liste beklenirken boş. Kadraj ve öndeki hap bundan gelir.
    private var cevredekiler: [Yakin] = []
    /// Ana ekran haritasına sığdırılan noktalar; değişmedikçe harita oynatılmaz.
    private var sigdirilan: [Konum] = []
    private var onde = false
    private var internetVar = false
    /// Bir indirme sürerken internet geldi; o indirme başarısız olursa yenisi denenir.
    private var agGeldi = false
    private var aramaAnaIcin = false

    /// `internet`: yalnız deneme derlemesinde, ağ dinlenmeden verilen sabit durum.
    init(depo: ListeDeposu, tercihler: Tercihler, konumBulucu: KonumBulucu, yolSoran: @escaping YolSoran, internet: Bool? = nil) {
        self.depo = depo
        self.tercihler = tercihler
        self.konumBulucu = konumBulucu
        self.yolSoran = yolSoran
        aracla = tercihler.aracla
        if konumBulucu.izin == .verildi { konumHali = .araniyor }
        izinKapali = konumBulucu.izin == .kapali
        haritayiBagla()
        konumBulucu.izinDegisti = { [weak self] in self?.izinDegisti() }
        if let v = internet { internetVar = v } else { ag.basla { [weak self] v in self?.internetDegisti(v) } }
        ciz()
        listeyiAc()
    }

    /// Gerçek sunucu, gerçek konum.
    static func gercek() -> Model {
        let servis = AppleYolServisi()
        return Model(depo: ListeDeposu(klasor: ListeDeposu.klasorum(), indir: agdanIndir()), tercihler: Tercihler(),
                     konumBulucu: KonumBulucu(), yolSoran: { istek, sonuc in servis.sor(istek, sonuc) })
    }

    private func haritayiBagla() {
        harita.etkin = false
        // Haberler ekran çizilirken de gelebilir; durum ancak sonra değiştirilir.
        harita.dokunuldu = { [weak self] e in
            DispatchQueue.main.async { if let s = self, s.kesifte { s.sec(e) } }
        }
        harita.bosaDokunuldu = { [weak self] in
            DispatchQueue.main.async { if let s = self, s.kesifte, s.secili != nil { s.sec(nil) } }
        }
        harita.ayrildi = { [weak self] in
            DispatchQueue.main.async {
                guard let s = self, s.kesifte, !s.ayrildi else { return }
                s.ayrildi = true
                s.dugmeleriCiz()
            }
        }
        harita.durdu = { [weak self] in
            DispatchQueue.main.async {
                guard let s = self else { return }
                s.haritaMesajiniCiz()
                if s.kesifte && s.hal != .eczane && !s.otuz { s.parmakKalkinca { [weak self] in self?.paneliCiz() } }
            }
        }
        harita.karoDegisti = { [weak self] in
            DispatchQueue.main.async { self?.haritaMesajiniCiz() }
        }
    }

    // --- Yaşam döngüsü ---

    /// Uygulama öne geliyor: biten nöbet bir an bile görünmesin diye hemen yeniden çizilir.
    func oneGeliyor() {
        if konumBulucu.izin == .verildi { izinKapali = false; konumuBul() }
        ciz()
    }

    func oneGeldi() {
        onde = true
        if liste != .yukleniyor { eskiyseYenile() }
        ciz()
    }

    func arkayaGidiyor() {
        onde = false
        saatIsi?.cancel()
    }

    func arkadaKaldi() {
        parmakDegisti(false)
        konumBulucu.iptal()
    }

    // --- Parmak ---

    /// Ekranda parmak var mı? Varken satırların sırası değişmez, kişi yanlış eczaneye dokunmasın.
    private var parmak = false
    private var parmakBekleyen: [() -> Void] = []
    private var parmakIsi: DispatchWorkItem?

    func parmakDegisti(_ v: Bool) {
        if v == parmak { return }
        parmak = v
        parmakIsi?.cancel()
        if v || parmakBekleyen.isEmpty { return }
        let olay = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            let l = self.parmakBekleyen
            self.parmakBekleyen = []
            for f in l { f() }
        }
        parmakIsi = olay
        DispatchQueue.main.asyncAfter(deadline: .now() + DOKUNMA_PAYI, execute: olay)
    }

    private func parmakKalkinca(_ f: @escaping () -> Void) {
        if parmak || !parmakBekleyen.isEmpty { parmakBekleyen.append(f) } else { f() }
    }

    // --- Liste ---

    private var hazir: Liste? { liste.hazirListe?.liste }

    private func listeyiAc() {
        let depo = self.depo
        listeIsi.async {
            let yerel = depo.yerel()
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if yerel.hazirListe != nil && self.liste.hazirListe == nil { self.liste = yerel; self.ciz() }
                self.yenile()
            }
        }
    }

    func yenile() {
        if yenileniyor { return }
        yenileniyor = true
        if liste == .yok { liste = .yukleniyor; ciz() }
        let depo = self.depo
        listeIsi.async {
            let y = depo.yenile()
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.parmakKalkinca { [weak self] in
                    guard let self = self else { return }
                    self.yenileniyor = false
                    self.liste = y
                    self.ciz()
                    if self.agGeldi { self.agGeldi = false; self.eskiyseYenile() }
                }
            }
        }
    }

    private func eskiyseYenile() {
        if liste == .yok { yenile(); return }
        if let h = liste.hazirListe, abs(Date().timeIntervalSince(h.indirildi)) > ESKIME { yenile() }
    }

    /// İnternet gelince eksik ya da eski liste kendiliğinden yenilenir.
    private func internetDegisti(_ v: Bool) {
        if v == internetVar { return }
        internetVar = v
        haritaMesajiniCiz()
        if liste == .yok { ciz() }
        if v {
            if yenileniyor { agGeldi = true } else { eskiyseYenile() }
            yoluSor()
        }
    }

    /// Biten nöbet kendiliğinden kaybolsun, "yarın" gibi sözler günü dönünce düzelsin.
    private var saatIsi: DispatchWorkItem?

    private func saatiKur() {
        saatIsi?.cancel()
        guard onde else { return }
        let simdi = Date()
        let kalan = hazir?.sonrakiDegisim(simdi).map { $0.timeIntervalSince(simdi) + 0.05 } ?? 300
        let olay = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.eskiyseYenile()
            self.parmakKalkinca { [weak self] in self?.ciz() }
        }
        saatIsi = olay
        DispatchQueue.main.asyncAfter(deadline: .now() + min(300, max(0.05, kalan)), execute: olay)
    }

    // --- Konum ---

    /// Kişi "Konumumu kullan" ya da "Bulunduğum yer" dedi.
    private func konumuKullan() {
        switch konumBulucu.izin {
        case .verildi: konumuBul()
        case .sorulmadi: konumBulucu.izinIste()
        // iOS izin penceresini bir kez gösterir; sonrası Ayarlar'dadır.
        case .kapali: adresAc(UIApplication.openSettingsURLString)
        }
    }

    private func izinDegisti() {
        switch konumBulucu.izin {
        case .verildi:
            izinKapali = false
            if konum == nil { konumuBul() }
        case .kapali:
            izinKapali = true
            if konumHali == .araniyor { konumHali = .yok }
            ciz()
        case .sorulmadi:
            break
        }
    }

    private func konumuBul() {
        if konum == nil { konumHali = .araniyor; ciz() }
        konumBulucu.bul { [weak self] k in
            self?.parmakKalkinca { [weak self] in self?.konumGeldi(k) }
        }
    }

    private func konumGeldi(_ k: Konum?) {
        let eski = konum
        if let k = k {
            konum = k
            konumHali = .bulundu
            // Büyük harita eski yerin çevresinde kaldı.
            if kesifte {
                if let e = eski { if uzaklik(e, k) > YER_DEGISTI_KM { ayrildi = true } } else { ayrildi = true }
            }
        } else if eski == nil {
            konumHali = .bulunamadi
        }
        ciz()
    }

    // --- Araçla uzaklık ---

    private let yolDefteri = YolDefteri()
    private var yolIsi: DispatchWorkItem?

    private static func ms() -> Int64 { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }

    private func yollar(_ nereden: Konum?) -> [Konum: Yol] {
        guard let n = nereden, aracla else { return [:] }
        return yolDefteri.yollar(n)
    }

    /// Bilinmeyen yollar varsa sorar. Aynı anda tek bölüm sürer, bitince buraya yeniden gelinir. Hata kişiye söylenmez, kuş uçuşu kalır.
    private func yoluSor() {
        yolIsi?.cancel()
        guard aracla, hazir != nil, onde, internetVar, let nereden = basvuru() else { return }
        guard let hepsi = yolDefteri.istek(nereden, cevredekiler, secili: secili?.konum, enCok: kesifte ? EN_COK_YOL : ANA_EKRAN_YOLU) else { return }
        let simdi = Model.ms()
        guard let bekle = yolDefteri.bekle(simdi, min(YOL_BOLUMU, hepsi.hedefler.count)) else { return }
        if bekle > 0 {
            let olay = DispatchWorkItem { [weak self] in self?.yoluSor() }
            yolIsi = olay
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(Int(bekle)), execute: olay)
            return
        }
        let istek = hepsi.ilk(min(YOL_BOLUMU, yolDefteri.kalan(simdi)))
        yolDefteri.basladi(simdi, istek.hedefler.count)
        yolSoran(istek) { [weak self] gelen, tamam in
            self?.parmakKalkinca { [weak self] in
                guard let self = self else { return }
                if tamam { self.yolDefteri.geldi(istek, gelen) } else { self.yolDefteri.olmadi(Model.ms(), istek, gelen: gelen) }
                if tamam || !gelen.isEmpty { self.yolGeldi() } else { self.yoluSor() }
            }
        }
    }

    private func yolGeldi() {
        let eski = cevredekiler.prefix(3).map { $0.eczane }
        ciz()
        // En yakınlar değişti: harita hâlâ başvuru noktasındaysa yenileri kadraja girsin.
        if kesifte, !ayrildi, secili == nil, hal != .liste, eski != cevredekiler.prefix(3).map({ $0.eczane }), let b = basvuru() { cevresineOdaklan(b) }
    }

    func araclaDegisti(_ v: Bool) {
        tercihler.aracla = v
        aracla = v
        ciz()
    }

    // --- Çizim ---

    /// Uzaklıkların ölçüldüğü yer.
    private func basvuru() -> Konum? {
        if kesifte, let g = gezilen, g.tur == .mahalle { return g.merkez }
        return konum ?? seciliMahalle()?.merkez
    }

    /// Ana ekran için seçilen yer mahalleyse o.
    private func seciliMahalle() -> Yer? {
        guard let y = tercihler.seciliYer, y.tur == .mahalle else { return nil }
        return y
    }

    /// Konum yokken onun yerine geçen yer.
    private func konumYerine() -> Yer? { konum == nil ? tercihler.seciliYer : nil }

    /// `nereden`'in ili; gerekmediği için hesaplanmadıysa nil.
    private func ili(_ nereden: Konum?) -> String? { nereden != nil && nereden == ilYeri ? ilKodu : nil }

    private func sirala(_ l: [Eczane], _ nereden: Konum?, _ yollar: [Konum: Yol]) -> [Yakin] {
        nereden == nil ? mahalleSirasi(l) : yakinlar(l, nereden).yollu(yollar)
    }

    private func ciz() {
        let an = Date()
        simdi = an
        let l = hazir
        let nereden = basvuru()
        let y = yollar(nereden)
        acik = l.map { sirala($0.acik(an), nereden, y) } ?? []
        sonra = l.map { sirala($0.baslayacak(an), nereden, y) } ?? []
        if let l = l, let n = nereden {
            let yer = (kesifte ? gezilen : nil) ?? konumYerine()
            cevredekiler = l.anaDurum(an, nereden: n, yer: yer, ilKodu: ili(n)).yollu(y).eczaneler
        } else {
            cevredekiler = []
        }
        // Seçili eczanenin nöbeti bitmiş olabilir.
        if let s = secili, !(acik + sonra).contains(where: { $0.eczane == s }) {
            sec((acik + sonra).first { $0.eczane.ad == s.ad && $0.eczane.adres == s.adres }?.eczane)
        }
        if !kesifte { anaCiz(l, an) }
        haritayiCiz()
        if kesifte { paneliCiz(); dugmeleriCiz() } else { anaKamera(canlandir: true) }
        saatiKur()
        yoluSor()
    }

    private func haritayiCiz() {
        let yer = (kesifte ? gezilen : nil) ?? konumYerine()
        var igne: Konum?
        if let y = yer, y.tur == .mahalle { igne = y.merkez }
        harita.ciz(acik: acik, sonra: sonra, cevredekiler: cevredekiler, ben: konum, igne: igne, secili: secili)
    }

    /// Ana ekranda kişinin yeri haritanın ortasındadır, en yakın eczane kadraja girer.
    private func anaKamera(canlandir: Bool) {
        let nereden = konum ?? seciliMahalle()?.merkez
        let noktalar: [Konum]
        if let n = nereden {
            noktalar = [n] + cevredekiler.compactMap { $0.eczane.konum }.prefix(3)
        } else if let y = tercihler.seciliYer {
            noktalar = alanNoktalari(y)
        } else {
            noktalar = TURKIYE
        }
        if noktalar == sigdirilan { return }
        sigdirilan = noktalar
        if let n = nereden { harita.odaklan(.cevre(n, igne: konum == nil), canlandir: canlandir) } else { harita.odaklan(.alan(noktalar, enCok: 15.5), canlandir: canlandir) }
    }

    /// İnternet yokken ve bakılan yerin haritası inmediyse haritanın yerinde bir söz durur.
    private func haritaMesajiniCiz() {
        let v = !internetVar && !harita.karoVar
        if v != haritaMesaji { haritaMesaji = v }
    }

    private func anaCiz(_ l: Liste?, _ simdi: Date) {
        let yer = konumYerine()
        let nereden = konum ?? seciliMahalle()?.merkez
        icerik = anaIcerik(l, simdi, nereden, yer)
        digerVar = l != nil && (nereden != nil || yer != nil)
        yerAdi = yer.map { adi($0) }
        buyur = !internetsizListesiz()
    }

    /// İnternet de kayıtlı liste de yok: gösterilecek ne eczane ne harita var.
    private func internetsizListesiz() -> Bool { !internetVar && liste == .yok }

    private func anaIcerik(_ l: Liste?, _ simdi: Date, _ nereden: Konum?, _ yer: Yer?) -> AnaIcerik {
        if internetsizListesiz() { return .mesaj(baslik: Yazilar.internetYokBaslik, metin: Yazilar.internetYokMetin, dugmeler: [.tekrarDene]) }
        if nereden == nil && yer == nil {
            switch konumHali {
            case .araniyor, .bulundu:
                return .mesaj(baslik: Yazilar.konumAraniyor, metin: nil, dugmeler: [.yerSec])
            case .bulunamadi:
                return .mesaj(baslik: Yazilar.konumBulunamadiBaslik, metin: Yazilar.konumBulunamadiMetin, dugmeler: [.yerSec, .konumumuTekrarBul])
            case .yok:
                return .mesaj(baslik: Yazilar.konumYokBaslik, metin: izinKapali ? Yazilar.konumAyarMetin : Yazilar.konumYokMetin, dugmeler: [.konumumuKullan, .yerSec])
            }
        }
        guard let l = l else {
            if liste == .yukleniyor { return .mesaj(baslik: Yazilar.listeAliniyor, metin: nil, dugmeler: []) }
            return .mesaj(baslik: Yazilar.listeAlinamadi, metin: Yazilar.internetYok, dugmeler: [.tekrarDene, .eDevlet])
        }
        ilHesapla(l, simdi, nereden)
        switch l.anaDurum(simdi, nereden: nereden, yer: yer, ilKodu: ili(nereden)).yollu(yollar(nereden)) {
        case .acik(let e, let disinda):
            guard let y = yer else { return .enYakin(baslik: Yazilar.enYakin, eczaneler: e, notVar: false) }
            if nereden != nil { return .enYakin(baslik: Yazilar.mahalleyeEnYakin(y.ad), eczaneler: e, notVar: false) }
            if disinda { return .hepsi(baslik: Yazilar.ilcedeYok(y.ad), eczaneler: Array(e.prefix(5))) }
            return .hepsi(baslik: y.tur == .ilce ? Yazilar.ilcedeSayi(y.ad, e.count) : Yazilar.yerdeSayi(y.ad, e.count), eczaneler: e)
        case .baslayacak(let e):
            return nereden != nil ? .enYakin(baslik: Yazilar.simdiYok, eczaneler: e, notVar: true) : .hepsi(baslik: Yazilar.simdiYok, eczaneler: e)
        case .listeYok(let d):
            if d.ilKapali { return .mesaj(baslik: Yazilar.ilListesiYok, metin: Yazilar.ilListesiYokMetin, dugmeler: [.yerSec]) }
            var dugmeler: [Dugme] = [.tekrarDene]
            if d.eDevlet { if d.bekleniyor { dugmeler.insert(.eDevlet, at: 0) } else { dugmeler.append(.eDevlet) } }
            return .mesaj(baslik: d.bekleniyor ? Yazilar.listeBekleniyor : Yazilar.listeAlinamadi,
                          metin: guncellik(l, ili(nereden) ?? yer.map { Yazi.sade($0.il) }, simdi), dugmeler: dugmeler)
        }
    }

    private func adi(_ y: Yer) -> String { y.tur == .ilce ? Yazilar.ilceAdi(y.ad) : y.ad }

    private func guncellik(_ l: Liste, _ il: String?, _ simdi: Date) -> String {
        Yazi.guncellendi(l.iller.first { $0.kod == il }?.guncellendi ?? l.olusturuldu, simdi)
    }

    /// Yakında açık eczane yoksa kişinin ili bulunur: kendi ilinin listesi gelmemiş olabilir.
    private func ilHesapla(_ l: Liste, _ simdi: Date, _ nereden: Konum?) {
        guard let n = nereden, n != ilYeri, l.ilGerekli(simdi, n) else { return }
        ilYeri = n
        ilKodu = nil
        if KKTC.kutu.icerir(n) { ilKodu = "kktc"; return }
        yerler.iste({ y -> String? in y?.enYakin(n).map { Yazi.sade($0.il) } }, { [weak self] il in
            guard let self = self, self.ilYeri == n else { return }
            self.ilKodu = il
            self.ciz()
        })
    }

    func bas(_ d: Dugme) {
        switch d {
        case .tekrarDene: yenile()
        case .eDevlet: adresAc(E_DEVLET)
        case .yerSec: aramaAc(anaIcin: true, yazarak: false)
        case .konumumuKullan, .konumumuTekrarBul: konumuKullan()
        }
    }

    // --- Büyük harita ---

    /// Ana ekrandaki küçük haritaya dokunuldu; nokta haritanın sol üstüne göre.
    func haritayaDokunuldu(_ p: CGPoint) { buyut(harita.eczaneBul(p)) }

    func buyut(_ e: Eczane? = nil, _ yeniHal: PanelHali = .gorunenler) {
        if kesifte || internetsizListesiz() { return }
        kesifte = true
        ayrildi = false
        otuz = yeniHal == .liste
        seciliOncesi = .gorunenler
        secili = e
        hal = e != nil ? .eczane : yeniHal
        harita.etkin = true
        ciz()
        if e != nil { harita.odaklan(.secili, canlandir: true) } else if let b = basvuru() { cevresineOdaklan(b) }
    }

    func kucult() {
        if !kesifte { return }
        kesifte = false
        gezilen = nil
        secili = nil
        seciliBilgi = nil
        ayrildi = false
        otuz = false
        hal = .gorunenler
        harita.etkin = false
        sigdirilan = []
        ciz()
    }

    /// Ekran döndü: yatayda liste büyümez, alanın listesi zaten tam boydadır.
    func yatayDegisti(_ v: Bool) {
        if v && kesifte && hal == .liste && !otuz { gecir(.gorunenler) }
    }

    func gecir(_ h: PanelHali) {
        guard kesifte else { return }
        hal = h
        if h == .gorunenler { otuz = false }
        if secili != nil { harita.odaklan(.secili, canlandir: true) }
        paneliCiz()
        dugmeleriCiz()
    }

    func otuzuGoster() {
        otuz = true
        gecir(.liste)
    }

    /// Paneldeki yazılı düğme.
    func panelDugmesi() {
        if panel.listeYok { yenile() } else { gecir(hal == .liste ? .gorunenler : .liste) }
    }

    /// `e` boşsa listeye dönülür.
    func sec(_ e: Eczane?) {
        if e != nil && hal != .eczane { seciliOncesi = hal }
        secili = e
        guard kesifte else { return }
        haritayiCiz()
        gecir(e != nil ? .eczane : seciliOncesi)
        yoluSor()
    }

    private func paneliCiz() {
        let an = Date()
        if let s = secili {
            guard let y = (acik + sonra).first(where: { $0.eczane == s }) else { return }
            seciliBilgi = SeciliBilgi(yakin: y, guncel: hazir.map { guncellik($0, s.il, an) } ?? "")
        } else {
            let yeni = panelListesi(an)
            if yeni != panel { panel = yeni }
        }
    }

    private func panelListesi(_ simdi: Date) -> PanelListesi {
        let l = hazir
        let nereden = basvuru()
        // Liste gelmediyse "eczane yok" denmez; ülkede hiç nöbetçi görünmemesi de listenin eskidiğini gösterir.
        if acik.isEmpty && sonra.isEmpty {
            if let l = l, let yer = nereden ?? harita.alan()?.orta, let e = l.eksik(simdi, yer: yer, ilKodu: ili(nereden)) { return bekleyen(e.durum, l, e.il, simdi) }
            if liste == .yukleniyor { return PanelListesi(baslik: Yazilar.listeAliniyor) }
            return PanelListesi(baslik: internetVar ? Yazilar.listeAlinamadi : Yazilar.internetYokBaslik,
                                alt: internetVar ? Yazilar.internetYok : Yazilar.internetYokMetin, listeYok: true)
        }
        let yer = gezilen ?? konumYerine()
        func alt(_ l: [Yakin]) -> String {
            let aracla = l.contains { $0.yol != nil }
            // İlçeye bakılırken de uzaklıklar ana ekranda seçili mahalleye göredir.
            var mahalle: Yer?
            if let g = gezilen, g.tur == .mahalle { mahalle = g } else if konum == nil { mahalle = seciliMahalle() }
            if let m = mahalle { return aracla ? Yazilar.uzaklikMahalleden(m.ad) : Yazilar.uzaklikMahalleye(m.ad) }
            if konum != nil { return aracla ? Yazilar.uzaklikKonumdan : Yazilar.uzaklikKonuma }
            return Yazilar.mahalleSirasi
        }
        if otuz, let n = nereden {
            // Ana ekrandaki gibi: kendi ilinin listesi beklenirken yüzlerce km ötedekiler "en yakın" diye gösterilmez.
            if let l = l, case .listeYok(let d) = l.anaDurum(simdi, nereden: n, yer: nil, ilKodu: ili(n)) { return bekleyen(d, l, ili(n), simdi) }
            let a = acik.enYakinlar(EN_COK)
            let s = sonra.enYakinlar(EN_COK - a.count)
            return PanelListesi(baslik: a.isEmpty ? Yazilar.simdiYok : Yazilar.enYakinSayi(a.count), alt: alt(a + s), acik: a, sonra: s)
        }
        // Büyüyen liste değişmez: haritanın gösterdiği alanınki kalır.
        guard let gorunen = harita.alan() else {
            let a = acik.enYakinlar(EN_COK)
            return PanelListesi(baslik: Yazilar.enYakinSayi(a.count), alt: alt(a), acik: a)
        }
        // Konumu olmayan eczane haritada görünmez, seçilen yerdeyse yine de listelenir.
        func icinde(_ y: Yakin) -> Bool {
            if let k = y.eczane.konum { return gorunen.kutu.icerir(k) }
            return yer?.icerir(y.eczane) ?? false
        }
        let a = acik.filter { icinde($0) }
        let s = sonra.filter { icinde($0) }
        let otuzVar = nereden != nil && acik.count > a.count
        if !a.isEmpty { return PanelListesi(baslik: Yazilar.buAlanda(a.count), alt: alt(a + s), acik: a, sonra: s, otuzVar: otuzVar) }
        // Listesi gelmemiş ilde "eczane yok" denmez.
        if s.isEmpty, let l = l {
            let bilinen = ilYeri.map { gorunen.kutu.icerir($0) } == true ? ilKodu : nil
            if let e = l.eksik(simdi, yer: gorunen.orta, ilKodu: bilinen) { return bekleyen(e.durum, l, e.il, simdi) }
        }
        var enYakin: Eczane?
        var enAz = Double.greatestFiniteMagnitude
        for y in acik {
            guard let k = y.eczane.konum else { continue }
            let u = uzaklik(gorunen.orta, k)
            if u < enAz { enAz = u; enYakin = y.eczane }
        }
        return PanelListesi(baslik: Yazilar.buAlandaYok, alt: s.isEmpty ? nil : alt(s), sonra: s, bos: enYakin, otuzVar: otuzVar)
    }

    private func bekleyen(_ d: ListeYok, _ l: Liste, _ il: String?, _ simdi: Date) -> PanelListesi {
        if d.ilKapali { return PanelListesi(baslik: Yazilar.ilListesiYok, alt: Yazilar.ilListesiYokMetin, listeYok: true) }
        return PanelListesi(baslik: d.bekleniyor ? Yazilar.listeBekleniyor : Yazilar.listeAlinamadi, alt: guncellik(l, il, simdi), listeYok: true)
    }

    private func dugmeleriCiz() {
        gezilenAdi = gezilen.map { adi($0) }
        let yerVar = tercihler.seciliYer != nil
        let goster = (ayrildi || gezilen != nil || secili != nil) && (konum != nil || yerVar)
        donYazisi = goster ? (konum == nil && yerVar ? Yazilar.yerimeDon : Yazilar.konumumaDon) : nil
    }

    /// Aranan yeri bırakır, kişinin yerine ve ona en yakın eczanelere döner.
    func konumaDon() {
        gezilen = nil
        ayrildi = false
        // Haritaya dönülüyor, üstünü büyük liste kapatmasın.
        seciliOncesi = .gorunenler
        secili = nil
        hal = .gorunenler
        otuz = false
        ciz()
        if let k = konum ?? seciliMahalle()?.merkez { cevresineOdaklan(k) } else if let y = tercihler.seciliYer { alanaOdaklan(y) }
    }

    private func cevresineOdaklan(_ k: Konum) { harita.odaklan(.cevre(k, igne: k != konum), canlandir: true) }

    private func alanaOdaklan(_ y: Yer) { harita.odaklan(.alan(alanNoktalari(y), enCok: 13.5), canlandir: true) }

    /// İlçenin sınırı çoğu yerde boş kırları da kapsar; nöbetçisi varsa merkezi ve nöbetçileri gösterilir.
    /// Kaynaktaki konumların birkaçı yanlış; ilçenin dışına düşen kadrajı bozmasın.
    private func alanNoktalari(_ yer: Yer) -> [Konum] {
        var ilcede: [Konum] = []
        if yer.tur == .ilce {
            for y in acik.isEmpty ? sonra : acik {
                if let k = y.eczane.konum, yer.icerir(y.eczane), yer.kutu.icerir(k) { ilcede.append(k) }
            }
        }
        if !ilcede.isEmpty { return ilcede + [yer.merkez] }
        return [Konum(enlem: yer.kutu.guney, boylam: yer.kutu.bati), Konum(enlem: yer.kutu.kuzey, boylam: yer.kutu.dogu)]
    }

    // --- Arama ve Hakkında ---

    func aramaAc(anaIcin: Bool, yazarak: Bool, metin: String = "") {
        aramaAnaIcin = anaIcin
        arama = AramaIstegi(yakin: konum ?? tercihler.seciliYer?.merkez, sonYerler: tercihler.sonYerler, nobetciler: acik.map { $0.eczane },
                            ilSecilir: !anaIcin, yazarak: yazarak, metin: metin)
    }

    func aramaKapat() { arama = nil }

    func bulundugumYer() {
        arama = nil
        if konum == nil { kucult(); konumuKullan() } else if kesifte { konumaDon() } else if !aramaAnaIcin { buyut() }
    }

    func yerSecildi(_ yer: Yer) {
        arama = nil
        tercihler.sonYerler = [yer] + tercihler.sonYerler
        if aramaAnaIcin { tercihler.seciliYer = yer; ciz() } else { yereGit(yer) }
    }

    private func yereGit(_ yer: Yer) {
        if !kesifte && internetsizListesiz() { return }
        gezilen = yer
        ayrildi = false
        secili = nil
        seciliOncesi = .gorunenler
        hal = .gorunenler
        otuz = false
        if kesifte { ciz() } else { buyut() }
        if yer.tur == .mahalle { cevresineOdaklan(yer.merkez) } else { alanaOdaklan(yer) }
    }

    func hakkinda(_ v: Bool) { hakkindaAcik = v }

    /// Ekran okuyucunun geri hareketi. Sıra: seçili eczane, büyük liste, büyük harita.
    func geri() {
        guard kesifte else { return }
        switch hal {
        case .eczane: sec(nil)
        case .liste: gecir(.gorunenler)
        case .gorunenler: kucult()
        }
    }

    // --- Dışarıya açılanlar ---

    func adresAc(_ adres: String) {
        guard let u = URL(string: adres) else { uygulamaYok = true; return }
        UIApplication.shared.open(u, options: [:]) { [weak self] oldu in
            DispatchQueue.main.async { if !oldu { self?.uygulamaYok = true } }
        }
    }

    func telefonEt(_ e: Eczane) {
        guard let t = e.tel else { return }
        adresAc("tel:" + t.filter { $0 == "+" || ($0 >= "0" && $0 <= "9") })
    }

    /// Apple Haritalar'da araçla yol tarifi. Konumu olmayan eczane adresiyle aranır.
    func yolTarifi(_ e: Eczane) {
        if let k = e.konum {
            let hedef = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: k.enlem, longitude: k.boylam)))
            hedef.name = e.ad
            if !hedef.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving]) { uygulamaYok = true }
            return
        }
        let il = hazir?.iller.first { $0.kod == e.il }?.ad ?? e.il
        var u = URLComponents(string: "https://maps.apple.com/")
        u?.queryItems = [URLQueryItem(name: "daddr", value: [e.ad, e.adres, e.ilce, il].joined(separator: ", ")), URLQueryItem(name: "dirflg", value: "d")]
        if let a = u?.url?.absoluteString { adresAc(a) } else { uygulamaYok = true }
    }
}
