import Foundation

struct Konum: Hashable {
    let enlem: Double
    let boylam: Double
}

struct Eczane: Hashable {
    /// İl kodu: "ankara", "kktc".
    var il: String
    var ilce: String
    var ad: String
    var adres: String
    var tel: String?
    var konum: Konum?
    var baslangic: Date
    var bitis: Date
}

struct IlDurumu: Equatable {
    let kod: String
    let ad: String
    let varMi: Bool
    let guncellendi: Date?
}

struct Liste: Equatable {
    let olusturuldu: Date
    let iller: [IlDurumu]
    let eczaneler: [Eczane]

    enum OkumaHatasi: Error { case bozukTarih }

    /// tum.json'u okur. Metin bozuk ya da yarımsa hata atar; tek bozuk kayıt bütün listeyi geçersiz kılar.
    static func oku(_ veri: Data) throws -> Liste {
        let ham = try JSONDecoder().decode(HamListe.self, from: veri)
        let bicim = ISO8601DateFormatter()
        bicim.formatOptions = [.withInternetDateTime]
        func an(_ s: String) throws -> Date {
            guard let d = bicim.date(from: s) else { throw OkumaHatasi.bozukTarih }
            return d
        }
        var iller: [IlDurumu] = []
        for i in ham.iller {
            var guncellendi: Date?
            if let g = i.guncellendi { guncellendi = try an(g) }
            iller.append(IlDurumu(kod: i.kod, ad: i.ad, varMi: i.durum == "var", guncellendi: guncellendi))
        }
        var eczaneler: [Eczane] = []
        eczaneler.reserveCapacity(ham.eczaneler.count)
        for e in ham.eczaneler {
            eczaneler.append(Eczane(
                il: e.il, ilce: e.ilce, ad: e.ad, adres: e.adres, tel: e.tel,
                konum: gecerliKonum(e.enlem, e.boylam),
                baslangic: try an(e.baslangic), bitis: try an(e.bitis)
            ))
        }
        return Liste(olusturuldu: try an(ham.olusturuldu), iller: iller, eczaneler: eczaneler)
    }

    /// Dünyanın dışındaki sayı konum değildir; eczane listede km'siz kalır.
    private static func gecerliKonum(_ enlem: Double?, _ boylam: Double?) -> Konum? {
        guard let e = enlem, let b = boylam, abs(e) <= 85, abs(b) <= 180 else { return nil }
        return Konum(enlem: e, boylam: b)
    }
}

private struct HamListe: Decodable {
    let olusturuldu: String
    let iller: [HamIl]
    let eczaneler: [HamEczane]
}

private struct HamIl: Decodable {
    let kod: String
    let ad: String
    let durum: String
    let guncellendi: String?
}

private struct HamEczane: Decodable {
    let il: String
    let ilce: String
    let ad: String
    let adres: String
    let tel: String?
    let enlem: Double?
    let boylam: Double?
    let baslangic: String
    let bitis: String
}
