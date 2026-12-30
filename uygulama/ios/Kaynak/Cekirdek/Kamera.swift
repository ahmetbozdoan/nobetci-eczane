import Foundation

/// Haritanın ortasındaki yer ve yakınlık. Yakınlık, 512 noktalık karoya göredir (Android ile aynı ölçü).
struct Kamera: Equatable {
    let merkez: Konum
    let zoom: Double
}

/// Bundan uzaktan bakınca mahalle seçilmez olur: 400 noktalık harita yaklaşık 3 km gösterir.
let MAHALLE_ZOOM = 13.0

/// Eczane çok yakın olsa da bundan fazla yaklaşılmaz; çevredeki sokaklar da görünsün.
let EN_YAKIN_ZOOM = 14.5

/// Hapın, ait olduğu noktanın hangi yanında durduğu.
enum Yon { case ust, alt, sol, sag }

/// Kapladığı yer, nokta (pt); y aşağı doğru artar.
struct Oran: Equatable {
    var sol: Double
    var ust: Double
    var sag: Double
    var alt: Double

    init(_ sol: Double, _ ust: Double, _ sag: Double, _ alt: Double) {
        self.sol = sol; self.ust = ust; self.sag = sag; self.alt = alt
    }

    func kesisir(_ o: Oran) -> Bool { sol < o.sag && o.sol < sag && ust < o.alt && o.ust < alt }
    func kaydir(_ x: Double, _ y: Double) -> Oran { Oran(sol + x, ust + y, sag + x, alt + y) }
    func icinde(_ x: Double, _ y: Double) -> Bool { x >= sol && x <= sag && y >= ust && y <= alt }
}

/// En yakın ya da seçili eczanenin km yazan hapı.
struct Hap: Equatable {
    let en: Double
    let boy: Double

    /// Noktanın yarıçapı ve noktanın ortasından hapa kadar olan ara.
    static let NOKTA = 7.5
    static let DIKEY = 11.0
    static let YATAY = 16.0

    /// Noktasıyla birlikte kapladığı yer, noktaya göre.
    func yer(_ y: Yon) -> Oran {
        switch y {
        case .ust: return Oran(-en / 2, -Hap.DIKEY - boy, en / 2, Hap.NOKTA)
        case .alt: return Oran(-en / 2, -Hap.NOKTA, en / 2, Hap.DIKEY + boy)
        case .sol: return Oran(-Hap.YATAY - en, -boy / 2, Hap.NOKTA, boy / 2)
        case .sag: return Oran(-Hap.NOKTA, -boy / 2, Hap.YATAY + en, boy / 2)
        }
    }

    /// Yalnız hapın kendisi, noktasız.
    func govde(_ y: Yon) -> Oran {
        var o = yer(y)
        switch y {
        case .ust: o.alt = -Hap.DIKEY
        case .alt: o.ust = Hap.DIKEY
        case .sol: o.sag = -Hap.YATAY
        case .sag: o.sol = Hap.YATAY
        }
        return o
    }
}

/// Hapın durabileceği yanlar. Başvuru işaretinden (iğne ya da mavi nokta) uzağa bakan yan seçilir;
/// böylece hangi yakınlıkta olunursa olunsun hap işareti örtmez.
/// `dx`, `dy`: eczanenin işarete göre yeri, y aşağı doğru. İğnenin gövdesi yukarıda durduğundan kuzeydeki hap onun yanına konur.
func yonler(_ dx: Double, _ dy: Double, igne: Bool) -> [Yon] {
    var l: [Yon] = []
    if dy > 0 { l.append(.alt) } else if !igne { l.append(.ust) }
    l.append(dx >= 0 ? .sag : .sol)
    return l
}

struct Cevre: Equatable {
    let kamera: Kamera
    let yon: Yon
}

/// Haritanın düğmelerle örtülmeyen bölümü. `en` x `boy` haritanın tamamı, gerisi pencerenin kenarları.
struct Pencere: Equatable {
    var en: Double
    var boy: Double
    var sol: Double
    var ust: Double
    var sag: Double
    var alt: Double

    static let KARO = 512.0
    /// Diğer eczanelerin noktaya ortalanmış küçük hapı.
    static let KUCUK_HAP = Oran(-26, -15, 26, 15)

    init(_ en: Double, _ boy: Double, _ sol: Double, _ ust: Double, _ sag: Double, _ alt: Double) {
        self.en = en; self.boy = boy; self.sol = sol; self.ust = ust; self.sag = sag; self.alt = alt
    }

    /// Bütün noktaları pencereye sığdıran kamera. Nokta yoksa nil.
    func sigdir(_ noktalar: [Konum], enCok: Double = 15.5, enAz: Double = 4) -> Kamera? {
        let xler = noktalar.map { Pencere.x($0.boylam) }
        let yler = noktalar.map { Pencere.y($0.enlem) }
        guard let x0 = xler.min(), let x1 = xler.max(), let y0 = yler.min(), let y1 = yler.max() else { return nil }
        let olcek = min(max(1, sag - sol) / (x1 - x0), max(1, alt - ust) / (y1 - y0))
        // Tek nokta sıfıra böler; sonuç sonsuzdur.
        let zoom = olcek.isFinite ? min(enCok, max(enAz, log2(olcek / Pencere.KARO))) : enCok
        return ortala(Konum(enlem: Pencere.enlem((y0 + y1) / 2), boylam: Pencere.boylam((x0 + x1) / 2)), zoom)
    }

    /// `k` pencerenin ortasına gelsin.
    func ortala(_ k: Konum, _ zoom: Double) -> Kamera {
        let boyut = Pencere.KARO * pow(2, zoom)
        let y = Pencere.y(k.enlem) + (boy / 2 - (ust + alt) / 2) / boyut
        let x = Pencere.x(k.boylam) + (en / 2 - (sol + sag) / 2) / boyut
        return Kamera(merkez: Konum(enlem: Pencere.enlem(y), boylam: Pencere.boylam(x)), zoom: zoom)
    }

    /// `orta` pencerenin tam ortasında; en yakın eczane hapıyla birlikte her zaman kadrajda.
    /// Sonraki ikisi ancak görüntü mahalle düzeyinde kalıyorsa kadraja alınır.
    /// `engel`: haritanın üstünde duran düğmeler, haritanın sol üstüne göre. Kadraja alınan hiçbir hap altında kalmaz.
    func cevre(_ orta: Konum, _ yakindakiler: [Konum], igne: Bool, hap: Hap, engel: Oran? = nil) -> Cevre {
        guard let ilk = yakindakiler.first else { return Cevre(kamera: ortala(orta, MAHALLE_ZOOM), yon: .ust) }
        func dx(_ k: Konum) -> Double { Pencere.x(k.boylam) - Pencere.x(orta.boylam) }
        func dy(_ k: Konum) -> Double { Pencere.y(k.enlem) - Pencere.y(orta.enlem) }
        func sigan(_ k: Konum, _ o: Oran) -> Double {
            let yatay = Pencere.yakinlik(dx(k), (sag - sol) / 2 - (dx(k) > 0 ? o.sag : -o.sol))
            let dikey = Pencere.yakinlik(dy(k), (alt - ust) / 2 - (dy(k) > 0 ? o.alt : -o.ust))
            return min(yatay, dikey)
        }
        func engelde(_ k: Konum, _ o: Oran, _ z: Double) -> Bool {
            guard let engel = engel else { return false }
            let b = Pencere.KARO * pow(2, z)
            return o.kaydir((sol + sag) / 2 + dx(k) * b, (ust + alt) / 2 + dy(k) * b).kesisir(engel)
        }
        // Uzaklaştıkça bütün haplar ortaya yaklaşır, düğmelerin altından çıkar.
        func temiz(_ z: Double, _ l: [(Konum, Oran)]) -> Double {
            var s = z
            while s > 4 && l.contains(where: { engelde($0.0, $0.1, s) }) { s -= 0.05 }
            return max(4, s)
        }
        var yon = Yon.ust
        var zoom = -1.0
        for y in yonler(dx(ilk), dy(ilk), igne: igne) {
            let o = hap.yer(y)
            let z = temiz(min(EN_YAKIN_ZOOM, max(4, sigan(ilk, o))), [(ilk, o)])
            if z > zoom { zoom = z; yon = y }
        }
        var icerde: [(Konum, Oran)] = [(ilk, hap.yer(yon))]
        for k in yakindakiler.dropFirst().prefix(2) {
            let yeni = icerde + [(k, Pencere.KUCUK_HAP)]
            let z = min(zoom, sigan(k, Pencere.KUCUK_HAP))
            if z < min(zoom, MAHALLE_ZOOM) { break }
            // Düğmelerin altından çıkarmak için mahalle düzeyinin biraz altına inilebilir.
            zoom = temiz(z, yeni)
            icerde = yeni
        }
        return Cevre(kamera: ortala(orta, zoom), yon: yon)
    }

    /// `uzak` (dünya 0..1) mesafenin `yer` noktaya sığdığı yakınlık.
    private static func yakinlik(_ uzak: Double, _ yer: Double) -> Double {
        uzak == 0 ? Double.greatestFiniteMagnitude : log2(max(4, yer) / abs(uzak) / KARO)
    }

    /// `k`'nın haritanın sol üstüne göre yeri.
    func nokta(_ kamera: Kamera, _ k: Konum) -> (x: Double, y: Double) {
        let b = Pencere.KARO * pow(2, kamera.zoom)
        return (en / 2 + (Pencere.x(k.boylam) - Pencere.x(kamera.merkez.boylam)) * b,
                boy / 2 + (Pencere.y(k.enlem) - Pencere.y(kamera.merkez.enlem)) * b)
    }

    /// Pencerenin ortasındaki yer.
    func orta(_ k: Kamera) -> Konum { yer(k, (sol + sag) / 2, (ust + alt) / 2) }

    /// Pencerede görünen alan.
    func gorunen(_ k: Kamera) -> Kutu {
        let a = yer(k, sol, alt)
        let b = yer(k, sag, ust)
        return Kutu(guney: a.enlem, bati: a.boylam, kuzey: b.enlem, dogu: b.boylam)
    }

    private func yer(_ k: Kamera, _ px: Double, _ py: Double) -> Konum {
        let boyut = Pencere.KARO * pow(2, k.zoom)
        return Konum(enlem: Pencere.enlem(Pencere.y(k.merkez.enlem) + (py - boy / 2) / boyut),
                     boylam: Pencere.boylam(Pencere.x(k.merkez.boylam) + (px - en / 2) / boyut))
    }

    // Web Mercator, dünya 0..1 aralığında. Apple'ın MKMapPoint'i de aynı izdüşümdür.
    static func x(_ boylam: Double) -> Double { boylam / 360 + 0.5 }
    static func y(_ enlem: Double) -> Double {
        let s = sin(radyan(enlem))
        return 0.5 - log((1 + s) / (1 - s)) / (4 * .pi)
    }
    static func boylam(_ x: Double) -> Double { (x - 0.5) * 360 }
    static func enlem(_ y: Double) -> Double { asin(tanh((0.5 - y) * 2 * .pi)) * 180 / .pi }
}
