import Foundation

/// Arama ekranının satırları. Hesap arka iş parçacığında yapılır.
struct AramaSatiri: Identifiable, Equatable {
    enum Tur: Equatable {
        case baslik(String)
        case yazi(String)
        case burasi
        /// `iner`: dokununca seçmez, içindekileri açar.
        case yer(Yer, ad: String, ust: String?, sayi: Int?, iner: Bool, son: Bool)
    }

    let id: Int
    let tur: Tur
}

enum AramaSatirlari {
    /// `yol`: gezilen yer; boş (iller), il ya da il ve ilçe.
    static func hazirla(_ y: Yerler, aranan: String, yol: [Yer], yakin: Konum?, son: [Yer], nobetciler: [Eczane], ilSecilir: Bool) -> [AramaSatiri] {
        let l: [AramaSatiri.Tur]
        if !Yazi.sade(aranan).isEmpty {
            l = ara(y, aranan, yakin, ilSecilir)
        } else if yol.isEmpty {
            l = iller(y, yakin, son, ilSecilir)
        } else if yol.count == 1 {
            l = ilceler(y, yol[0], nobetciler, ilSecilir)
        } else {
            l = mahalleler(y, yol[1], nobetciler)
        }
        return numarala(l)
    }

    static func numarala(_ l: [AramaSatiri.Tur]) -> [AramaSatiri] { l.enumerated().map { AramaSatiri(id: $0.offset, tur: $0.element) } }

    private static let kktc = AramaSatiri.Tur.yer(KKTC, ad: "KKTC", ust: nil, sayi: nil, iner: false, son: false)

    private static func ara(_ y: Yerler, _ aranan: String, _ yakin: Konum?, _ ilSecilir: Bool) -> [AramaSatiri.Tur] {
        let s = Yazi.sade(aranan)
        let kibris = s.count >= 3 && ("kktc".hasPrefix(s) || "kuzey kibris".contains(s))
        let l = (kibris ? [kktc] : []) + y.ara(aranan, yakin).map { satir($0, ilSecilir, son: false) }
        return l.isEmpty ? [.yazi(Yazilar.yerBulunamadi)] : l
    }

    private static func satir(_ y: Yer, _ ilSecilir: Bool, son: Bool) -> AramaSatiri.Tur {
        switch y.tur {
        case .il: return .yer(y, ad: y == KKTC ? y.ad : Yazilar.ilAdi(y.ad), ust: nil, sayi: nil, iner: !ilSecilir && y != KKTC, son: son)
        case .ilce: return .yer(y, ad: Yazilar.ilceAdi(y.ad), ust: y.il, sayi: nil, iner: false, son: son)
        case .mahalle: return .yer(y, ad: y.ad, ust: (y.ilce.map { $0 + ", " } ?? "") + y.il, sayi: nil, iner: false, son: son)
        }
    }

    private static func iller(_ y: Yerler, _ yakin: Konum?, _ son: [Yer], _ ilSecilir: Bool) -> [AramaSatiri.Tur] {
        var l: [AramaSatiri.Tur] = [.burasi]
        if !son.isEmpty {
            l.append(.baslik(Yazilar.sonBakilanlar))
            l += son.map { satir($0, ilSecilir, son: true) }
        }
        l.append(.baslik(Yazilar.iller))
        let benim = yakin.flatMap { y.enYakin($0)?.il }
        let sirali = sirala(y.iller())
        for i in sirali.filter({ $0.ad == benim }) + sirali.filter({ $0.ad != benim }) {
            l.append(.yer(i, ad: i.ad, ust: nil, sayi: nil, iner: true, son: false))
        }
        l.append(kktc)
        return l
    }

    private static func ilceler(_ y: Yerler, _ il: Yer, _ nobetciler: [Eczane], _ ilSecilir: Bool) -> [AramaSatiri.Tur] {
        let ildeki = nobetciler.filter { il.icerir($0) }
        var l: [AramaSatiri.Tur] = [.baslik(Yazilar.ilIlceleri(il.ad))]
        if ilSecilir { l.append(.yer(il, ad: Yazilar.ilinTamami(il.ad), ust: nil, sayi: ildeki.count, iner: false, son: false)) }
        for i in sirala(y.ilceler(il.ad)) {
            l.append(.yer(i, ad: i.ad, ust: nil, sayi: ildeki.filter { i.icerir($0) }.count, iner: true, son: false))
        }
        return l
    }

    private static func mahalleler(_ y: Yerler, _ ilce: Yer, _ nobetciler: [Eczane]) -> [AramaSatiri.Tur] {
        var l: [AramaSatiri.Tur] = [.baslik(Yazilar.ilceMahalleleri(ilce.ad))]
        l.append(.yer(ilce, ad: Yazilar.ilceninTamami(ilce.ad), ust: nil, sayi: nobetciler.filter { ilce.icerir($0) }.count, iner: false, son: false))
        for m in sirala(y.mahalleler(ilce.il, ilce.ad)) { l.append(.yer(m, ad: m.ad, ust: nil, sayi: nil, iner: false, son: false)) }
        return l
    }

    private static func sirala(_ l: [Yer]) -> [Yer] { l.kararliSirali { turkceSira($0.ad, $1.ad) } }
}
