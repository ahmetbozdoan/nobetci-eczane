import SwiftUI

/// Haritanın üstünde duran ana ekran. Üstteki saydam pencereden harita görünür; yatay telefonda harita solda, cevap sağdadır.
struct AnaKatman: View {
    let yer: Yerlesim
    /// Ad bandının yüksekliği.
    @Binding var bantBoyu: CGFloat
    @EnvironmentObject private var model: Model
    /// İçeriğin durum çubuğunun altına ne kadar girdiği, 0..1.
    @State private var kaydi: CGFloat = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            if yer.yatay { pencere.frame(width: yer.solKenar, height: yer.boyut.height) }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    if !yer.yatay { pencere.frame(height: yer.pencereBoyu) }
                    icerik.frame(minHeight: yer.boyut.height - (yer.yatay ? 0 : yer.pencereBoyu), alignment: .top)
                }
                .background(GeometryReader { g in
                    Color.clear.onChange(of: g.frame(in: .named("ana")).minY) { kaydiHesapla($0) }
                })
            }
            .coordinateSpace(name: "ana")
            .frame(width: yer.boyut.width - yer.solKenar, height: yer.boyut.height)
            .offset(x: yer.solKenar)
            // Kayan içerik durum çubuğunun yazılarına karışmasın.
            Color.white.opacity(Double(kaydi))
                .frame(width: yer.boyut.width - yer.solKenar, height: yer.kenar.top)
                .offset(x: yer.solKenar)
                .allowsHitTesting(false)
        }
    }

    private func kaydiHesapla(_ y: CGFloat) {
        let ust = max(1, yer.kenar.top)
        let v = min(1, max(0, (yer.yatay ? -y : -y - yer.pencereBoyu + 2 * ust) / ust))
        if v != kaydi { kaydi = v }
    }

    // --- Haritanın penceresi ---

    private var pencere: some View {
        ZStack(alignment: .top) {
            HaritaDokunma()
            VStack(spacing: 6) {
                bant.boyuOlc { bantBoyu = $0 }
                if model.haritaMesaji { Text(Yazilar.haritaInternet).ikincil().multilineTextAlignment(.center) }
                Spacer(minLength: 0)
            }
            .padding(.top, yer.kenar.top + 10)
            .padding(.horizontal, 14)
            .padding(.leading, sol)
            if model.buyur {
                VStack {
                    Spacer(minLength: 0)
                    HStack {
                        HaritaDugme(yazi: Yazilar.haritayiBuyut, simge: "arrow.up.left.and.arrow.down.right") { model.buyut() }
                        Spacer(minLength: 0)
                    }
                }
                .padding(.leading, 14 + sol)
                // Apple'ın işareti ve yasal bağlantısı düğmenin altında görünür kalır.
                .padding(.bottom, 34 + (yer.yatay ? yer.kenar.bottom : 0))
            }
        }
    }

    /// Yatayda çentiğin payı; harita çentiğin altına da uzanır.
    private var sol: CGFloat { yer.yatay ? yer.kenar.leading : 0 }

    /// Uygulamanın adı; dokununca Hakkında açılır.
    private var bant: some View {
        Button { model.hakkinda(true) } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    ad.lineLimit(1)
                    Spacer(minLength: 0)
                    ucretsiz.lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ad.solda()
                    ucretsiz.solda()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: Olcu.dokunma)
            .kart()
        }
        .buttonStyle(Basilan())
        .frame(maxWidth: Olcu.enCokEn)
        .accessibilityHint(Yazilar.hakkinda)
    }

    private var ad: some View { Text(Yazilar.uygulamaAdi).harf(17, .bold).foregroundColor(.metin) }
    private var ucretsiz: some View { Text(Yazilar.ucretsiz).harf(17, .bold).foregroundColor(.yesil) }

    // --- Cevap ---

    private var icerik: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                switch model.icerik {
                case .enYakin(let baslik, let l, let notVar):
                    ustSatir(baslik)
                    if let y = l.first { enYakin(y, notVar) }
                case .hepsi(let baslik, let l):
                    ustSatir(baslik)
                    satirlar(l, acikYaz: true, ilkiAracla: false)
                case .mesaj(let baslik, let metin, let dugmeler):
                    if let ad = model.yerAdi { ustSatir(ad) }
                    mesaj(baslik, metin, dugmeler)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
            .modifier(Sutun(yer: yer))
            Spacer(minLength: 0)
            if model.digerVar { diger }
        }
        .padding(.top, yer.yatay ? yer.kenar.top : 0)
        .background(Color.white)
    }

    private func ustSatir(_ s: String) -> some View {
        HStack(spacing: 8) {
            Text(s).harf(19).foregroundColor(.ikincil).solda()
            if model.yerAdi != nil { YaziDugme(yazi: Yazilar.degistir) { model.aramaAc(anaIcin: true, yazarak: false) }.padding(.trailing, -8) }
        }
    }

    @ViewBuilder private func enYakin(_ y: Yakin, _ notVar: Bool) -> some View {
        let e = y.eczane
        if let km = y.gosterilen {
            KmSatiri(sayi: Yazi.km(km), soz: Yazilar.kmSozu(y))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Yazilar.okunur(y) ?? "")
        }
        Text(e.ad).baslik().solda().padding(.top, 2)
        Text(Yazi.mahalleSokak(e)).metin().solda().padding(.top, 2)
        Text(notVar ? Yazi.basliyor(e, model.simdi) : Yazi.acik(e, model.simdi)).acikYazi(18, notVar ? .metin : .yesil).solda().padding(.top, 3)
        if notVar { Text(Yazilar.mesaiNotu).ikincil().solda().padding(.top, 3) }
        // Nöbet başlamadıysa aynı sözü hemen üstteki not söyler.
        if e.tel != nil && !notVar { Text(Yazilar.onceArayin).metin().solda().padding(.top, 10) }
        IkiDugme(eczane: e, yanYana: yer.yatay)
    }

    @ViewBuilder private func mesaj(_ baslik: String, _ metin: String?, _ dugmeler: [Dugme]) -> some View {
        Text(baslik).baslik().solda().padding(.top, 4)
        if let m = metin { Text(m).metin().solda().padding(.top, 6) }
        ForEach(Array(dugmeler.enumerated()), id: \.offset) { i, d in
            AnaDugme(yazi: d.yazi, simge: d.simge, soluk: i > 0) { model.bas(d) }.padding(.top, i == 0 ? 16 : 10)
        }
    }

    /// Büyük sayı ile satırların ölçüsü ayrıysa satır kendi ölçüsünü söyler.
    private func satirlar(_ l: [Yakin], acikYaz: Bool, ilkiAracla: Bool) -> some View {
        ForEach(Array(l.enumerated()), id: \.offset) { _, y in
            VStack(spacing: 0) {
                EczaneSatiri(y: y, simdi: model.simdi, acikYaz: acikYaz, olcu: (y.yol != nil) == ilkiAracla ? nil : (ilkiAracla ? Yazilar.kusUcusu : Yazilar.aracla)) { model.buyut(y.eczane) }
                Cizgi()
            }
        }
    }

    private var diger: some View {
        VStack(spacing: 0) {
            if case .enYakin(_, let l, _) = model.icerik {
                satirlar(Array(l.dropFirst().prefix(2)), acikYaz: false, ilkiAracla: l.first?.yol != nil)
                HStack(spacing: 0) {
                    YaziDugme(yazi: Yazilar.enYakinOtuz, boy: 56) { model.buyut(nil, .liste) }.frame(maxWidth: .infinity)
                    Color.cizgi.frame(width: 1, height: 56)
                    baskaYer
                }
            } else {
                baskaYer
            }
        }
        .modifier(Sutun(yer: yer))
        .padding(.bottom, yer.kenar.bottom)
        .background(Color.altZemin)
    }

    private var baskaYer: some View {
        YaziDugme(yazi: Yazilar.baskaYereBak, boy: 56) { model.aramaAc(anaIcin: false, yazarak: false) }.frame(maxWidth: .infinity)
    }
}

/// Yazı sütunu: kenar boşlukları ve en geniş hali. Zeminler ekranın kenarına kadar uzanır, yalnız yazılar çentikten kaçar.
private struct Sutun: ViewModifier {
    let yer: Yerlesim

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Olcu.kenar)
            .frame(maxWidth: Olcu.enCokEn)
            .padding(.trailing, yer.yatay ? yer.kenar.trailing : 0)
            .frame(maxWidth: .infinity)
    }
}

/// Büyük sayı ve yanındaki söz tek satırda durur: söz sığana kadar küçülür. Çok büyük yazıda ikinci satıra geçer.
private struct KmSatiri: View {
    let sayi: String
    let soz: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            satir(32)
            satir(28)
            satir(24)
            satir(21)
            VStack(alignment: .leading, spacing: 0) {
                buyukSayi
                Text(soz).harf(21, .heavy, .largeTitle).foregroundColor(.metin).solda()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func satir(_ boy: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            buyukSayi
            Text(soz).harf(boy, .heavy, .largeTitle).foregroundColor(.metin).lineLimit(1)
        }
        .fixedSize()
    }

    private var buyukSayi: some View { Text(sayi).harf(62, .heavy, .largeTitle).foregroundColor(.metin).lineLimit(1) }
}

/// Küçük harita kaydırılmaz: dokunmak da sürüklemeye başlamak da büyük haritayı açar.
private struct HaritaDokunma: View {
    @EnvironmentObject private var model: Model
    @State private var bitti = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { d in
                        if bitti || hypot(d.translation.width, d.translation.height) < 10 { return }
                        bitti = true
                        model.buyut()
                    }
                    .onEnded { d in
                        if !bitti { model.haritayaDokunuldu(d.location) }
                        bitti = false
                    }
            )
            // Aynı işi yazılı düğme yapar.
            .accessibilityHidden(true)
    }
}
