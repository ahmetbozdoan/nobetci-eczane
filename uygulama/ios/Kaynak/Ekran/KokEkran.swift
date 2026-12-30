import SwiftUI

/// Ekranın boyuna göre katmanların yerleri. Bütün ölçüler ekranın sol üstüne göredir.
struct Yerlesim: Equatable {
    let boyut: CGSize
    let kenar: EdgeInsets
    let buyukYazi: Bool

    /// Kısa ve yatay ekran: yatay tutulan telefon.
    var yatay: Bool { boyut.height < 480 && boyut.width > boyut.height }

    /// Yatayda sağdaki sütunun başladığı yer; dikeyde 0.
    var solKenar: CGFloat { yatay ? kenar.leading + ((boyut.width - kenar.leading - kenar.trailing) * 0.45).rounded() : 0 }

    /// Ana ekranda haritanın göründüğü bölümün boyu.
    var pencereBoyu: CGFloat {
        yatay ? boyut.height : kenar.top + min(320, max(buyukYazi ? 270 : 230, (boyut.height * 0.30).rounded()))
    }

    func cubukAlti(_ cubuk: CGFloat) -> CGFloat { kenar.top + 10 + cubuk + 10 }

    /// Panel "Görünenler" halindeyken üst kenarı.
    func gorunenUstu(_ cubuk: CGFloat) -> CGFloat {
        let enUst = cubukAlti(cubuk)
        return min(max(enUst, boyut.height - 200), max(enUst, (boyut.height * 0.56).rounded()))
    }

    /// Büyük haritanın panelin dışında kalan boyu. Liste büyükken harita kapalıdır; geri dönülecek boy esas alınır.
    func haritaBoyu(_ hal: PanelHali, _ cubuk: CGFloat, _ eczane: CGFloat) -> CGFloat {
        if yatay { return boyut.height }
        if hal == .eczane && eczane > 0 { return max(cubukAlti(cubuk) + 1, boyut.height - eczane) }
        return gorunenUstu(cubuk)
    }

    /// Haritanın arama alanının altında kalan boyu.
    private func acikBoy(_ cubuk: CGFloat, _ harita: CGFloat) -> CGFloat { harita - kenar.top - 10 - cubuk - (yatay ? kenar.bottom : 0) }

    /// Yakınlaştırma düğmeleri haritanın kısa penceresine sığmaz.
    func yakinlikSigar(_ cubuk: CGFloat, _ harita: CGFloat) -> Bool { acikBoy(cubuk, harita) > 250 }

    /// Seçili eczanenin kayan bilgilerine kalan en çok boy. Büyük yazıda haritadan çok eczanenin bilgisine yer verilir.
    func enCokBilgi(_ cubuk: CGFloat) -> CGFloat {
        let panel = (boyut.height - kenar.top - 10 - cubuk) * (buyukYazi ? 0.86 : 0.76)
        // Düğmeler, "Listeye dön" ve "Gitmeden önce arayın." satırı hep görünür kalır.
        return max(120, panel - (buyukYazi ? 330 : 260) - kenar.bottom)
    }

    // --- Haritaya verilenler ---

    func haritaBoyutu(kesifte: Bool, _ hal: PanelHali, _ cubuk: CGFloat, _ eczane: CGFloat) -> CGSize {
        CGSize(width: yatay ? solKenar : boyut.width, height: kesifte ? haritaBoyu(hal, cubuk, eczane) : pencereBoyu)
    }

    /// Haritanın kenarlarındaki düğmelerin payı; aradaki bölüm haritanın gerçekten görünen yeridir.
    func bosluk(kesifte: Bool, _ hal: PanelHali, cubuk: CGFloat, bant: CGFloat, _ eczane: CGFloat) -> UIEdgeInsets {
        let sol = kenar.leading
        let sag = yatay ? 0 : kenar.trailing
        let alt = yatay ? kenar.bottom : 0
        if !kesifte { return UIEdgeInsets(top: kenar.top + 16 + max(48, bant), left: sol + 6, bottom: alt + 84, right: sag + 6) }
        // Alttaki düğme kısa pencerede (küçük ekran) sayılmaz, yoksa haritaya yer kalmaz.
        let kisa = acikBoy(cubuk, haritaBoyu(hal, cubuk, eczane)) < 200
        return UIEdgeInsets(top: kenar.top + 16 + max(48, cubuk), left: sol + 8, bottom: alt + (kisa ? 34 : 84),
                            // "Konumuma dön" seçiliyken hep durur; kısa pencerede hap onun solunda kalır.
                            right: sag + 8 + (kisa && hal == .eczane ? 170 : 0))
    }

    /// Yakınlaştırma düğmelerinin haritadaki yeri; görünmüyorlarsa nil.
    func engel(kesifte: Bool, _ hal: PanelHali, _ cubuk: CGFloat, _ eczane: CGFloat) -> Oran? {
        guard kesifte else { return nil }
        let b = haritaBoyu(hal, cubuk, eczane)
        guard yakinlikSigar(cubuk, b) else { return nil }
        let sag = Double(haritaBoyutu(kesifte: true, hal, cubuk, eczane).width - (yatay ? 0 : kenar.trailing))
        let alt = Double(b - (yatay ? kenar.bottom : 0))
        return Oran(sag - 70, alt - 200, sag, alt - 84)
    }
}

/// Uygulamanın tek ekranı. Altta harita, üstünde ana ekran, büyük haritanın düğmeleri, arama ve Hakkında katmanları.
struct KokEkran: View {
    @EnvironmentObject private var model: Model
    @Environment(\.accessibilityReduceMotion) private var hareketAz
    @Environment(\.dynamicTypeSize) private var yaziBoyu
    @State private var cubukBoyu: CGFloat = 54
    @State private var bantBoyu: CGFloat = 48
    @State private var eczaneBoyu: CGFloat = 0

    private var gecis: Animation? { hareketAz ? nil : .easeOut(duration: 0.25) }

    var body: some View {
        ZStack {
            // Dıştaki okuyucu güvenli kenarları, içteki ekranın tamamını verir.
            GeometryReader { d in
                let kenar = d.safeAreaInsets
                GeometryReader { g in
                    katmanlar(Yerlesim(boyut: g.size, kenar: kenar, buyukYazi: yaziBoyu >= .xxxLarge))
                }
                .ignoresSafeArea()
            }
            .ignoresSafeArea(.keyboard)
            if let a = model.arama { AramaEkrani(istek: a, yerler: model.yerler).id(a.id).transition(.opacity).zIndex(1) }
            if model.hakkindaAcik { Hakkinda().transition(.opacity).zIndex(2) }
        }
        .animation(gecis, value: model.arama?.id)
        .animation(gecis, value: model.hakkindaAcik)
        .alert(Yazilar.uygulamaYok, isPresented: $model.uygulamaYok) { Button(Yazilar.tamam, role: .cancel) {} }
    }

    private func katmanlar(_ yer: Yerlesim) -> some View {
        let boyut = yer.haritaBoyutu(kesifte: model.kesifte, model.hal, cubukBoyu, eczaneBoyu)
        let ortulu = model.arama != nil || model.hakkindaAcik
        return ZStack(alignment: .topLeading) {
            Color(uiColor: Renk.haritaZemini)
            HaritaGorunumu(harita: model.harita, boyut: boyut,
                           bosluk: yer.bosluk(kesifte: model.kesifte, model.hal, cubuk: cubukBoyu, bant: bantBoyu, eczaneBoyu),
                           engel: yer.engel(kesifte: model.kesifte, model.hal, cubukBoyu, eczaneBoyu))
                .frame(width: boyut.width, height: boyut.height)
                .accessibilityHidden(!model.kesifte || (model.hal == .liste && !yer.yatay))
            // Harita yazıları saat ve pil simgelerine karışmasın.
            LinearGradient(stops: [.init(color: .white.opacity(0.9), location: 0), .init(color: .white.opacity(0.8), location: 0.7),
                                   .init(color: .white.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(width: boyut.width, height: yer.kenar.top + 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if model.kesifte {
                Kesif(yer: yer, cubukBoyu: $cubukBoyu, eczaneBoyu: $eczaneBoyu).transition(.opacity)
            } else {
                AnaKatman(yer: yer, bantBoyu: $bantBoyu).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: yer.boyut.width, height: yer.boyut.height, alignment: .topLeading)
        .clipped()
        .animation(gecis, value: model.kesifte)
        .animation(gecis, value: model.hal)
        // Üstte tam ekran bir katman varken alttakiler ekran okuyucuya kapanır.
        .accessibilityHidden(ortulu)
        .onAppear { model.yatayDegisti(yer.yatay) }
        .onChange(of: yer.yatay) { model.yatayDegisti($0) }
    }
}

/// Haritayı SwiftUI'ye yerleştirir. Haritanın kendisi Model'dedir, yeniden kurulmaz.
struct HaritaGorunumu: UIViewRepresentable {
    let harita: EczaneHaritasi
    let boyut: CGSize
    let bosluk: UIEdgeInsets
    let engel: Oran?

    func makeUIView(context: Context) -> UIView { harita.gorunum }

    func updateUIView(_ gorunum: UIView, context: Context) { harita.pencereVer(boyut, bosluk: bosluk, engel: engel) }
}
