import Foundation

struct Yakin: Equatable {
    var eczane: Eczane
    /// Kuş uçuşu.
    var km: Double?
    var yol: Yol?

    init(_ eczane: Eczane, km: Double?, yol: Yol? = nil) {
        self.eczane = eczane
        self.km = km
        self.yol = yol
    }

    /// Kişiye yazılan km: araçla, bilinmiyorsa kuş uçuşu.
    var gosterilen: Double? { yol?.km ?? km }
}

func radyan(_ derece: Double) -> Double { derece * .pi / 180 }

/// Kuş uçuşu uzaklık (Haversine), km.
func uzaklik(_ a: Konum, _ b: Konum) -> Double {
    let enlem = sin(radyan(b.enlem - a.enlem) / 2)
    let boylam = sin(radyan(b.boylam - a.boylam) / 2)
    let h = enlem * enlem + cos(radyan(a.enlem)) * cos(radyan(b.enlem)) * boylam * boylam
    return 2 * 6371.0088 * asin(min(1, h).squareRoot())
}

/// Yakından uzağa. Konumu olmayanlar km'siz ve sonda, ada göre durur.
func yakinlar(_ l: [Eczane], _ nereden: Konum?) -> [Yakin] {
    l.map { e -> Yakin in
        guard let n = nereden, let k = e.konum else { return Yakin(e, km: nil) }
        return Yakin(e, km: uzaklik(n, k))
    }
    .kararliSirali { a, b in
        let s = karsilastir(a.km ?? Double.greatestFiniteMagnitude, b.km ?? Double.greatestFiniteMagnitude)
        return s != .orderedSame ? s : turkceSira(a.eczane.ad, b.eczane.ad)
    }
}

// --- Sıralama yardımcıları ---

private let turkce = Locale(identifier: "tr_TR")

/// Türk alfabesine göre sıra; telefonun diline bağlı değildir.
func turkceSira(_ a: String, _ b: String) -> ComparisonResult {
    a.compare(b, options: [], range: nil, locale: turkce)
}

func karsilastir<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
    if a < b { return .orderedAscending }
    return b < a ? .orderedDescending : .orderedSame
}

extension Array {
    /// Eşit olanların yeri değişmez (Swift'in kendi sort'u bunu söz vermez).
    func kararliSirali(_ sira: (Element, Element) -> ComparisonResult) -> [Element] {
        enumerated().sorted { a, b in
            switch sira(a.element, b.element) {
            case .orderedAscending: return true
            case .orderedDescending: return false
            case .orderedSame: return a.offset < b.offset
            }
        }.map { $0.element }
    }
}
