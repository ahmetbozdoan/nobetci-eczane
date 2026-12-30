import SwiftUI

/// Büyük haritanın üstündeki arama alanı, harita düğmeleri ve panel.
struct Kesif: View {
    let yer: Yerlesim
    @Binding var cubukBoyu: CGFloat
    @Binding var eczaneBoyu: CGFloat
    @EnvironmentObject private var model: Model
    @Environment(\.accessibilityReduceMotion) private var hareketAz
    /// Liste paneli çekilirken parmağın gittiği yol.
    @State private var suruk: CGFloat = 0

    /// Haritanın yanında (yatayda) ya da altında duran panelin eni.
    private var panelEni: CGFloat { yer.yatay ? yer.boyut.width - yer.solKenar : min(Olcu.enCokEn, yer.boyut.width - yer.kenar.leading - yer.kenar.trailing) }
    private var haritaEni: CGFloat { yer.yatay ? yer.solKenar : yer.boyut.width }

    var body: some View {
        ZStack(alignment: .topLeading) {
            haritaUstu
            if model.hal == .eczane, let s = model.seciliBilgi {
                eczanePaneli(s).transition(.move(edge: yer.yatay ? .trailing : .bottom))
            } else {
                listePaneli.transition(.move(edge: yer.yatay ? .trailing : .bottom))
            }
        }
        .frame(width: yer.boyut.width, height: yer.boyut.height, alignment: .topLeading)
        .accessibilityAction(.escape) { model.geri() }
    }

    // --- Haritanın üstü ---

    private var haritaUstu: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 16) {
                cubuk.boyuOlc { cubukBoyu = $0 }
                if model.haritaMesaji { Text(Yazilar.haritaInternet).ikincil().multilineTextAlignment(.center) }
            }
            .padding(.top, yer.kenar.top + 10)
            .padding(.horizontal, 14)
            // Büyük liste haritayı kapatır; altta kalan düğmeler ekran okuyucuya da kapanır.
            if yer.yatay || model.hal != .liste { dugmeler }
        }
        .padding(.leading, yer.kenar.leading)
        .padding(.trailing, yer.yatay ? 0 : yer.kenar.trailing)
        .frame(width: haritaEni)
    }

    private var cubuk: some View {
        HStack(spacing: 0) {
            SimgeDugme(simge: "chevron.left", okunur: Yazilar.geri) { model.kucult() }
            Button { model.aramaAc(anaIcin: false, yazarak: true) } label: {
                Text(model.gezilenAdi ?? Yazilar.yerAra)
                    .harf(18)
                    .foregroundColor(model.gezilenAdi == nil ? .ikincil : .metin)
                    .solda()
                    .padding(.vertical, 6)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(Basilan())
            if model.gezilenAdi != nil { SimgeDugme(simge: "xmark", okunur: Yazilar.secimiSil) { model.konumaDon() } }
        }
        .padding(.horizontal, 3)
        .kart()
        .frame(maxWidth: Olcu.enCokEn)
    }

    private var dugmeler: some View {
        VStack(alignment: .trailing, spacing: 10) {
            Spacer(minLength: 0)
            if yer.yakinlikSigar(cubukBoyu, haritaBoyu) {
                SimgeDugme(simge: "plus", okunur: Yazilar.yaklastir, kartli: true) { model.harita.yaklas(1) }
                SimgeDugme(simge: "minus", okunur: Yazilar.uzaklastir, kartli: true) { model.harita.yaklas(-1) }
            }
            if let s = model.donYazisi {
                HaritaDugme(yazi: s, simge: "location.fill", simgeRengi: .mavi) { model.konumaDon() }
            } else {
                Color.clear.frame(width: 1, height: Olcu.dokunma).allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 14)
        // Apple'ın işareti ve yasal bağlantısı düğmelerin altında görünür kalır.
        .padding(.bottom, 30 + (yer.yatay ? yer.kenar.bottom : 0))
        .frame(height: max(0, haritaBoyu + min(0, suruk)))
    }

    private var haritaBoyu: CGFloat { yer.haritaBoyu(model.hal, cubukBoyu, eczaneBoyu) }

    // --- Liste paneli ---

    private var listeUstu: CGFloat { yer.yatay ? 0 : yer.cubukAlti(cubukBoyu) }
    private var gorunenUstu: CGFloat { yer.yatay ? 0 : yer.gorunenUstu(cubukBoyu) }

    private var listePaneli: some View {
        let ust = model.hal == .liste ? listeUstu : gorunenUstu
        let y = min(gorunenUstu, max(listeUstu, ust + suruk))
        return VStack(spacing: 0) {
            panelBasligi
            Cizgi()
            PanelSatirlari(altBosluk: ust - listeUstu + yer.kenar.bottom)
                // Liste değişince başa sarılır.
                .id(model.otuz)
        }
        .padding(.top, yer.yatay ? yer.kenar.top : 0)
        .padding(.trailing, yer.yatay ? yer.kenar.trailing : 0)
        .frame(width: panelEni, height: max(0, yer.boyut.height - listeUstu), alignment: .top)
        .background(PanelZemini(duz: yer.yatay))
        .offset(x: panelSolu, y: y)
    }

    private var panelSolu: CGFloat {
        yer.yatay ? yer.solKenar : yer.kenar.leading + (yer.boyut.width - yer.kenar.leading - yer.kenar.trailing - panelEni) / 2
    }

    private var panelBasligi: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !yer.yatay {
                Capsule().fill(Color.cizgi).frame(width: 40, height: 5).frame(maxWidth: .infinity).padding(.top, 8).padding(.bottom, 8)
            }
            Text(model.panel.baslik).baslik(21).solda()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    altYazi.fixedSize()
                    Spacer(minLength: 0)
                    panelDugmesi.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    altYazi.solda()
                    panelDugmesi
                }
            }
        }
        .padding(.top, yer.yatay ? 10 : 0)
        .padding(.horizontal, Olcu.kenar)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        .gesture(cekme, including: yer.yatay ? .subviews : .all)
    }

    private var altYazi: some View { Text(model.panel.alt ?? "").ikincil() }

    @ViewBuilder private var panelDugmesi: some View {
        if !yer.yatay || model.panel.listeYok || model.hal == .liste {
            Button { model.panelDugmesi() } label: {
                HStack(spacing: 6) {
                    Image(systemName: panelSimgesi).harf(15, .bold).accessibilityHidden(true)
                    Text(panelYazisi).harf(16, .bold)
                }
                .foregroundColor(.kirmiziKoyu)
                .padding(.horizontal, 12)
                .frame(minHeight: Olcu.dokunma)
                .background(RoundedRectangle(cornerRadius: Olcu.kose, style: .continuous).fill(Color.soluk))
            }
            .buttonStyle(Basilan())
        }
    }

    private var panelYazisi: String {
        if model.panel.listeYok { return Yazilar.tekrarDene }
        if model.hal != .liste { return Yazilar.listeyiBuyut }
        // Yatayda harita zaten yanda durur; en yakın 30 listesinden haritadakilere bununla dönülür.
        return yer.yatay ? Yazilar.haritadakileriGoster : Yazilar.haritayiGoster
    }

    private var panelSimgesi: String {
        if model.panel.listeYok { return "arrow.clockwise" }
        return model.hal == .liste ? "map" : "chevron.up"
    }

    private var cekme: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { suruk = $0.translation.height }
            .onEnded { d in
                let ust = model.hal == .liste ? listeUstu : gorunenUstu
                // Hızla bırakılan panel, gideceği yere göre yerleşir.
                let varis = ust + d.predictedEndTranslation.height
                withAnimation(hareketAz ? nil : .easeOut(duration: 0.25)) {
                    suruk = 0
                    model.gecir(varis < (listeUstu + gorunenUstu) / 2 ? .liste : .gorunenler)
                }
            }
    }

    // --- Seçili eczane ---

    private func eczanePaneli(_ s: SeciliBilgi) -> some View {
        let e = s.yakin.eczane
        let basladi = e.baslangic <= model.simdi
        return VStack(alignment: .leading, spacing: 0) {
            YaziDugme(yazi: Yazilar.listeyeDon, simge: "chevron.left") { model.sec(nil) }.padding(.leading, 10).padding(.top, 6)
            SeciliBilgiler(s: s, enCok: yer.yatay ? nil : yer.enCokBilgi(cubukBoyu))
                .id(e)
            Cizgi().padding(.horizontal, Olcu.kenar)
            VStack(alignment: .leading, spacing: 0) {
                if e.tel != nil && basladi { Text(Yazilar.onceArayin).metin().solda().padding(.top, 10) }
                IkiDugme(eczane: e, yanYana: yer.yatay)
            }
            .padding(.horizontal, Olcu.kenar)
            .padding(.bottom, 14 + yer.kenar.bottom)
        }
        .padding(.top, yer.yatay ? yer.kenar.top : 0)
        .padding(.trailing, yer.yatay ? yer.kenar.trailing : 0)
        .frame(width: panelEni, height: yer.yatay ? yer.boyut.height : nil, alignment: .top)
        .background(PanelZemini(duz: yer.yatay))
        .boyuOlc { eczaneBoyu = $0 }
        .frame(height: yer.boyut.height, alignment: .bottom)
        .offset(x: panelSolu)
    }
}

/// Üst köşeleri yuvarlak beyaz zemin; yatayda düz.
private struct PanelZemini: View {
    let duz: Bool

    var body: some View {
        if duz {
            Color.white
        } else {
            // Alt köşelerin yuvarlağı ekranın dışında kalır.
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white).padding(.bottom, -40)
                .shadow(color: .black.opacity(0.2), radius: 8)
        }
    }
}

/// Seçili eczanenin bilgileri; panele sığmazsa kendi içinde kayar.
private struct SeciliBilgiler: View {
    let s: SeciliBilgi
    /// Bilgilerin en çok kaplayacağı boy; nil ise kalan yerin tamamı.
    let enCok: CGFloat?
    @State private var boy: CGFloat = 0
    @EnvironmentObject private var model: Model

    var body: some View {
        ScrollView {
            icerik.boyuOlc { boy = $0 }
        }
        .frame(maxHeight: enCok.map { min($0, max(boy, 1)) } ?? .infinity)
    }

    private var icerik: some View {
        let e = s.yakin.eczane
        let basladi = e.baslangic <= model.simdi
        let adres = Yazi.adres(e.adres)
        return VStack(alignment: .leading, spacing: 0) {
            Text(e.ad).baslik().solda()
            Text(basladi ? Yazi.acik(e, model.simdi) : Yazi.basliyor(e, model.simdi)).acikYazi(18, basladi ? .yesil : .metin).solda().padding(.top, 3)
            if let u = Yazilar.uzaklik(s.yakin) {
                Text(u).kalin().solda().padding(.top, 3).accessibilityLabel(Yazilar.okunur(s.yakin) ?? u)
            }
            if !basladi { Text(Yazilar.mesaiNotu).ikincil().solda().padding(.top, 3) }
            bolum(Yazilar.adres, adres.isEmpty ? e.ilce : adres)
            bolum(Yazilar.telefon, e.tel.map { Yazi.telefon($0) } ?? Yazilar.telefonYok)
            Cizgi().padding(.top, 12)
            Text(s.guncel).ikincil().solda().padding(.top, 10)
            if s.yakin.yol != nil { Text(Yazilar.sureNotu).ikincil().solda() }
        }
        .padding(.horizontal, Olcu.kenar)
        .padding(.bottom, 10)
    }

    private func bolum(_ ad: String, _ deger: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Cizgi().padding(.top, 10)
            Text(ad).ikincil().solda().padding(.top, 8)
            Text(deger).kalin().solda().textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Paneldeki eczaneler.
private struct PanelSatirlari: View {
    let altBosluk: CGFloat
    @EnvironmentObject private var model: Model

    var body: some View {
        let p = model.panel
        let hepsi = p.acik + p.sonra
        // Uzaklık yazılıysa yer zaten belli.
        let ilceli = hepsi.contains { $0.km == nil } && Set(hepsi.map { $0.eczane.ilce }).count > 1
        // Listede araçla km de var: kuş uçuşu olan satır bunu ayrıca söyler.
        let karisik = hepsi.contains { $0.yol != nil }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if p.acik.isEmpty, let b = p.bos {
                    AnaDugme(yazi: Yazilar.enYakininiGoster(b.ad), simge: "mappin.and.ellipse", soluk: true) { model.sec(b) }
                        .padding(.horizontal, Olcu.kenar).padding(.vertical, 12)
                }
                satirlar(p.acik, ilceli, karisik)
                if !p.sonra.isEmpty {
                    Text(Yazilar.sonraBaslayacak).ikincil().solda().accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, Olcu.kenar).padding(.top, 14).padding(.bottom, 6)
                    satirlar(p.sonra, ilceli, karisik)
                }
                if p.otuzVar {
                    AnaDugme(yazi: Yazilar.enYakinOtuzuGoster, simge: "list.bullet", soluk: true) { model.otuzuGoster() }
                        .padding(.horizontal, Olcu.kenar).padding(.vertical, 12)
                }
            }
            .padding(.bottom, altBosluk)
        }
    }

    private func satirlar(_ l: [Yakin], _ ilceli: Bool, _ karisik: Bool) -> some View {
        ForEach(l, id: \.eczane) { y in
            VStack(spacing: 0) {
                EczaneSatiri(y: y, simdi: model.simdi, ilceli: ilceli, olcu: karisik && y.yol == nil && y.km != nil ? Yazilar.kusUcusu : nil) { model.sec(y.eczane) }
                    .padding(.horizontal, Olcu.kenar)
                Cizgi()
            }
        }
    }
}
