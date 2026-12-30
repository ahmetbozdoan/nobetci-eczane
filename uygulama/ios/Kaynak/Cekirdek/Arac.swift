import Foundation

/// Araçla uzaklık ve süre.
struct Yol: Hashable {
    let km: Double
    let saniye: Double
}

/// Bundan yakına yürünür; tek yön yollar 100 metredeki eczaneyi "araçla 1 km" gösterir. Kuş uçuşu, km.
private let YURUME_KM = 0.5
/// Yolu sorulan en çok eczane.
let EN_COK_YOL = 30
/// Ana ekranda üç eczane görünür; kuş uçuşu en yakın bu kadarının yolu, sırayı bulmaya yeter.
let ANA_EKRAN_YOLU = 10
/// Başvuru bu kadar oynayana dek eldeki yollar geçerlidir, km.
private let OYNAMA_KM = 0.2

extension Array where Element == Yakin {
    /// Bilinen yolları işler ve sıralar: önce yürünecek yakınlar, sonra araçla km'si bilinenler, sonra kuş uçuşu, en sonda km'sizler.
    func yollu(_ yollar: [Konum: Yol]) -> [Yakin] {
        if yollar.isEmpty { return self }
        func grup(_ y: Yakin) -> Int {
            guard let km = y.km else { return 3 }
            if km < YURUME_KM { return 0 }
            return y.yol != nil ? 1 : 2
        }
        return map { y -> Yakin in
            guard let km = y.km, km >= YURUME_KM, let k = y.eczane.konum else { return y }
            var yeni = y
            yeni.yol = yollar[k]
            return yeni
        }
        .kararliSirali { a, b in
            let g = karsilastir(grup(a), grup(b))
            return g != .orderedSame ? g : karsilastir(a.gosterilen ?? 0, b.gosterilen ?? 0)
        }
    }

    /// Kuş uçuşu en yakın `n` eczane, listedeki sırasıyla.
    func enYakinlar(_ n: Int) -> [Yakin] {
        if count <= n { return self }
        let sirali = kararliSirali { karsilastir($0.km ?? Double.greatestFiniteMagnitude, $1.km ?? Double.greatestFiniteMagnitude) }
        let secilen = Set(sirali.prefix(Swift.max(0, n)).map { $0.eczane })
        return filter { secilen.contains($0.eczane) }
    }
}

extension AnaDurum {
    /// Ana ekranın cevabı da aynı sırayla verilir.
    func yollu(_ yollar: [Konum: Yol]) -> AnaDurum {
        switch self {
        case .acik(let l, let disinda): return .acik(l.yollu(yollar), yerinDisinda: disinda)
        case .baslayacak(let l): return .baslayacak(l.yollu(yollar))
        case .listeYok: return self
        }
    }
}

/// Yol servisine ne zaman ne sorulacağı ve gelen yanıtlar. Yalnız bellektedir, ana iş parçacığında kullanılır; anlar ms.
/// Apple her eczaneyi ayrı istekle yanıtlar ve bir uygulamaya dakikada yaklaşık 50 istek tanır; burada altında kalınır.
final class YolDefteri {
    struct Istek: Equatable {
        let basvuru: Konum
        let hedefler: [Konum]

        /// Kotaya sığan bölümü.
        func ilk(_ n: Int) -> Istek { Istek(basvuru: basvuru, hedefler: Array(hedefler.prefix(max(0, n)))) }
    }

    static let KOTA = 45
    static let KOTA_SURESI: Int64 = 60_000
    private static let SUSMA_MS: Int64 = 60_000
    private static let EN_COK_SAYFA = 5

    /// Bir başvuru noktasından sorulanlar.
    private struct Sayfa {
        let basvuru: Konum
        var yollar: [Konum: Yol] = [:]
        var sorulan: Set<Konum> = []
    }

    /// En son yanıtı gelen önde. Mahalleye bakıp dönen kişi için yeniden istek atılmaz.
    private var sayfalar: [Sayfa] = []
    private var suruyor = false
    private var enErken = Int64.min
    private var hatalar = 0
    /// Son dakikada atılan istekler.
    private var gecmis: [(an: Int64, adet: Int)] = []

    private func sayfa(_ basvuru: Konum) -> Sayfa? {
        sayfalar.filter { uzaklik($0.basvuru, basvuru) < OYNAMA_KM }.min { uzaklik($0.basvuru, basvuru) < uzaklik($1.basvuru, basvuru) }
    }

    /// `basvuru`'dan bilinen yollar, eczanenin yerine göre.
    func yollar(_ basvuru: Konum) -> [Konum: Yol] { sayfa(basvuru)?.yollar ?? [:] }

    /// Sorulması gereken bir şey yoksa nil. `secili`: seçili eczanenin yeri, en yakınlardan olmasa da sorulur ve öne alınır.
    func istek(_ basvuru: Konum, _ liste: [Yakin], secili: Konum?, enCok: Int = EN_COK_YOL) -> Istek? {
        let s = sayfa(basvuru)
        // Kişi biraz oynayınca otuzuncu eczane değişip yeni istek doğurmasın diye sıra ilk başvuruya göredir.
        let nereden = s?.basvuru ?? basvuru
        var gorulen: Set<Konum> = []
        let yerler = liste.compactMap { $0.eczane.konum }.filter { gorulen.insert($0).inserted }
        let yakin = yerler.kararliSirali { karsilastir(uzaklik(nereden, $0), uzaklik(nereden, $1)) }.prefix(enCok)
        var hedefler: [Konum] = []
        if let k = secili, !yakin.contains(k) { hedefler.append(k) }
        // Yürünecek yakınlıktakiler de sorulur: kişi biraz oynayınca sınırın dışında kalabilirler.
        hedefler += yakin
        if let sorulan = s?.sorulan { hedefler = hedefler.filter { !sorulan.contains($0) } }
        if !hedefler.contains(where: { uzaklik(basvuru, $0) >= YURUME_KM }) { return nil }
        return Istek(basvuru: nereden, hedefler: hedefler)
    }

    /// Bu dakika içinde daha kaç istek atılabilir.
    func kalan(_ simdi: Int64) -> Int {
        max(0, YolDefteri.KOTA - gecmis.reduce(0) { $0 + (simdi - $1.an < YolDefteri.KOTA_SURESI ? $1.adet : 0) })
    }

    /// `adet` istek atılmadan önce beklenecek süre; süren istek varsa nil.
    func bekle(_ simdi: Int64, _ adet: Int = 1) -> Int64? {
        if suruyor { return nil }
        if enErken > simdi { return enErken - simdi }
        var bos = kalan(simdi)
        let gerek = min(adet, YolDefteri.KOTA)
        if bos >= gerek { return 0 }
        for g in gecmis where simdi - g.an < YolDefteri.KOTA_SURESI {
            bos += g.adet
            if bos >= gerek { return g.an + YolDefteri.KOTA_SURESI - simdi }
        }
        return YolDefteri.KOTA_SURESI
    }

    func basladi(_ simdi: Int64, _ adet: Int = 1) {
        suruyor = true
        gecmis.removeAll { simdi - $0.an >= YolDefteri.KOTA_SURESI }
        gecmis.append((an: simdi, adet: adet))
    }

    /// `sonuc`: hedeflerin sırasıyla; yolu bulunamayan nil.
    func geldi(_ i: Istek, _ sonuc: [Yol?]) {
        suruyor = false
        hatalar = 0
        isle(i, sonuc)
    }

    private func isle(_ i: Istek, _ sonuc: [Yol?]) {
        var s = Sayfa(basvuru: i.basvuru)
        if let n = sayfalar.firstIndex(where: { $0.basvuru == i.basvuru }) { s = sayfalar.remove(at: n) }
        for (h, y) in zip(i.hedefler, sonuc) {
            s.sorulan.insert(h)
            // Yol kuş uçuşundan kısa olamaz; öyleyse nokta yanlış yola oturtulmuştur.
            if let y = y, y.km >= uzaklik(i.basvuru, h) * 0.9 { s.yollar[h] = y }
        }
        sayfalar.insert(s, at: 0)
        if sayfalar.count > YolDefteri.EN_COK_SAYFA { sayfalar.removeLast(sayfalar.count - YolDefteri.EN_COK_SAYFA) }
    }

    /// İstek yarıda kaldı: yanıtı gelen ilk hedefler saklanır, kalanı bir süre sorulmaz.
    func olmadi(_ simdi: Int64, _ i: Istek? = nil, gelen: [Yol?] = []) {
        if let i = i, !gelen.isEmpty { isle(i, gelen) }
        suruyor = false
        enErken = simdi + (YolDefteri.SUSMA_MS << Int64(min(hatalar, 4)))
        hatalar += 1
    }
}
