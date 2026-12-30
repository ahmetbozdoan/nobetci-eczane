import Foundation

/// Telefonda kalan seçimler.
final class Tercihler {
    private let kayit: UserDefaults

    init(_ kayit: UserDefaults = .standard) { self.kayit = kayit }

    /// Konum yokken ana ekranda konumun yerine geçen yer.
    var seciliYer: Yer? {
        get { yerleriOku(kayit.string(forKey: "seciliYer")).first }
        set {
            if let y = newValue { kayit.set(yerleriYaz([y]), forKey: "seciliYer") } else { kayit.removeObject(forKey: "seciliYer") }
        }
    }

    /// Uzaklık araçla hesaplansın mı? Kapalıyken yol hesabı için hiçbir yer gönderilmez.
    var aracla: Bool {
        get { kayit.object(forKey: "aracla") as? Bool ?? true }
        set { kayit.set(newValue, forKey: "aracla") }
    }

    /// Son bakılanlar, en yeni önce. Yineleneni ve üçten fazlası atılır.
    var sonYerler: [Yer] {
        get { yerleriOku(kayit.string(forKey: "sonYerler")) }
        set { kayit.set(yerleriYaz(newValue), forKey: "sonYerler") }
    }
}

private let EN_COK_YER = 3

private struct YerKaydi: Codable {
    let tur: String
    let ad: String
    let ilce: String?
    let il: String
    let konum: [Double]
    let kutu: [Double]
}

func yerleriYaz(_ l: [Yer]) -> String {
    var secilen: [Yer] = []
    for y in l where secilen.count < EN_COK_YER {
        if secilen.contains(where: { $0.tur == y.tur && $0.ad == y.ad && $0.ilce == y.ilce && $0.il == y.il }) { continue }
        secilen.append(y)
    }
    let kayitlar = secilen.map { y in
        YerKaydi(tur: y.tur.rawValue, ad: y.ad, ilce: y.ilce, il: y.il, konum: [y.merkez.enlem, y.merkez.boylam],
                 kutu: [y.kutu.guney, y.kutu.bati, y.kutu.kuzey, y.kutu.dogu])
    }
    guard let v = try? JSONEncoder().encode(kayitlar) else { return "[]" }
    return String(decoding: v, as: UTF8.self)
}

/// Eski sürümden kalan ya da bozuk kayıt boş liste sayılır.
func yerleriOku(_ s: String?) -> [Yer] {
    guard let s = s, let l = try? JSONDecoder().decode([YerKaydi].self, from: Data(s.utf8)) else { return [] }
    var yerler: [Yer] = []
    for y in l {
        guard let tur = YerTuru(rawValue: y.tur), y.konum.count == 2, y.kutu.count == 4 else { return [] }
        yerler.append(Yer(tur: tur, ad: y.ad, ilce: y.ilce, il: y.il, merkez: Konum(enlem: y.konum[0], boylam: y.konum[1]),
                          kutu: Kutu(guney: y.kutu[0], bati: y.kutu[1], kuzey: y.kutu[2], dogu: y.kutu[3])))
    }
    return yerler
}
