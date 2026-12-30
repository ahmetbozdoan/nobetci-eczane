import SwiftUI

/// Arama ekranının durumu. Her açılışta yeniden kurulur.
@MainActor
final class AramaModeli: ObservableObject {
    @Published var metin: String { didSet { if metin != oldValue { yazildi() } } }
    @Published private(set) var satirlar: [AramaSatiri] = []
    /// Üst listeye dönünce kalınan satır.
    @Published private(set) var kalinan = 0

    private let istek: AramaIstegi
    private let yerler: YerKaynagi
    /// Gezilen yer: boş (iller), il ya da il ve ilçe.
    private var yol: [Yer] = []
    private var inilenler: [Int] = []
    // Geç gelen eski sonuç yenisinin yerine geçmesin.
    private var no = 0

    init(_ istek: AramaIstegi, _ yerler: YerKaynagi) {
        self.istek = istek
        self.yerler = yerler
        metin = istek.metin
        yenile()
    }

    private func yazildi() {
        no += 1
        let bu = no
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self = self, self.no == bu else { return }
            self.yenile()
        }
    }

    func altinaIn(_ yer: Yer, _ satir: Int) {
        if metin.isEmpty {
            inilenler.append(satir)
            yol = yer.tur == .il ? [yer] : yol + [yer]
        } else {
            // Aramadan inilince geri dönülecek yer iller listesinin başıdır.
            inilenler = [0]
            yol = [yer]
            metin = ""
        }
        yenile()
    }

    /// Önce yazıyı siler, sonra bir üst listeye çıkar. Yapacak bir şey yoksa false: ekran kapanır.
    func geri() -> Bool {
        if !metin.isEmpty { metin = ""; return true }
        if yol.isEmpty { return false }
        yol.removeLast()
        yenile(inilenler.popLast() ?? 0)
        return true
    }

    /// Satırları arka iş parçacığında hazırlar; ilk seferde yer listesi de orada açılır.
    private func yenile(_ satir: Int = 0) {
        no += 1
        let bu = no
        let aranan = metin
        let yol = self.yol
        let i = istek
        // Liste hazırsa bu yazı hiç görünmez.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self = self, self.no == bu, self.satirlar.isEmpty else { return }
            self.satirlar = AramaSatirlari.numarala([.yazi(Yazilar.yerlerAciliyor)])
        }
        yerler.iste({ y -> [AramaSatiri] in
            guard let y = y else { return AramaSatirlari.numarala([.burasi]) }
            return AramaSatirlari.hazirla(y, aranan: aranan, yol: yol, yakin: i.yakin, son: i.sonYerler, nobetciler: i.nobetciler, ilSecilir: i.ilSecilir)
        }, { [weak self] l in
            guard let self = self, self.no == bu else { return }
            // Geciken "açılıyor" yazısı hazır listenin yerine geçmesin.
            self.no += 1
            self.satirlar = l
            self.kalinan = satir
        })
    }
}

/// İl, ilçe ve mahalle seçme ekranı. Yazarak ya da listeden inerek seçilir.
struct AramaEkrani: View {
    let istek: AramaIstegi
    @StateObject private var arama: AramaModeli
    @EnvironmentObject private var model: Model
    @FocusState private var yaziyor: Bool

    init(istek: AramaIstegi, yerler: YerKaynagi) {
        self.istek = istek
        _arama = StateObject(wrappedValue: AramaModeli(istek, yerler))
    }

    var body: some View {
        VStack(spacing: 0) {
            ust
            Cizgi()
            ScrollViewReader { kaydir in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(arama.satirlar) { s in satir(s).id(s.id) }
                    }
                    .frame(maxWidth: Olcu.enCokEn)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.immediately)
                .onChange(of: arama.satirlar) { _ in kaydir.scrollTo(arama.kalinan, anchor: arama.kalinan == 0 ? .top : .center) }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .onAppear { if istek.yazarak { yaziyor = true } }
        .accessibilityAction(.escape) { geri() }
        .accessibilityAddTraits(.isModal)
    }

    private func geri() { if !arama.geri() { yaziyor = false; model.aramaKapat() } }

    private var ust: some View {
        HStack(spacing: 0) {
            SimgeDugme(simge: "chevron.left", okunur: Yazilar.geri) { geri() }
            TextField(Yazilar.yerAra, text: $arama.metin)
                .harf(18)
                .foregroundColor(.metin)
                .focused($yaziyor)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .minimumScaleFactor(0.6)
                .frame(minHeight: 54)
            if !arama.metin.isEmpty {
                SimgeDugme(simge: "xmark", okunur: Yazilar.yaziyiSil) { arama.metin = ""; yaziyor = true }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
    }

    @ViewBuilder private func satir(_ s: AramaSatiri) -> some View {
        switch s.tur {
        case .baslik(let b):
            Text(b).ikincil().solda().accessibilityAddTraits(.isHeader).padding(.horizontal, Olcu.kenar).padding(.top, 14).padding(.bottom, 6)
        case .yazi(let y):
            Text(y).metin().solda().padding(.horizontal, Olcu.kenar).padding(.vertical, 18)
        case .burasi:
            YerSatiri(ad: Yazilar.bulundugumYer, simge: "location.fill", simgeRengi: .mavi) { yaziyor = false; model.bulundugumYer() }
        case .yer(let yer, let ad, let ust, let sayi, let iner, let son):
            YerSatiri(ad: ad, ust: ust, sayi: sayi, iner: iner, simge: son ? "clock" : nil) {
                yaziyor = false
                if iner { arama.altinaIn(yer, s.id) } else { model.yerSecildi(yer) }
            }
        }
    }
}

private struct YerSatiri: View {
    let ad: String
    var ust: String?
    var sayi: Int?
    var iner = false
    var simge: String?
    var simgeRengi: Color = .ikincil
    let eylem: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: eylem) {
                HStack(spacing: 0) {
                    if let s = simge { Image(systemName: s).harf(19, .semibold).foregroundColor(simgeRengi).padding(.trailing, 14).accessibilityHidden(true) }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            yazilar.fixedSize()
                            Spacer(minLength: 0)
                            sayiYazisi.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 0) { yazilar.solda(); sayiYazisi }
                    }
                    if iner { Image(systemName: "chevron.right").harf(16, .bold).foregroundColor(.ikincil).padding(.leading, 8).accessibilityHidden(true) }
                }
                .padding(.horizontal, Olcu.kenar)
                .padding(.vertical, 8)
                .frame(minHeight: 60)
            }
            .buttonStyle(BasilanSatir())
            Cizgi()
        }
    }

    private var yazilar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ad).kalin()
            if let u = ust { Text(u).ikincil() }
        }
    }

    @ViewBuilder private var sayiYazisi: some View {
        if let n = sayi { Text(Yazilar.nobetciSayisi(n)).ikincil() }
    }
}
