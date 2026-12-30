import Foundation
import XCTest
@testable import NobetciEczane

func an(_ s: String) -> Date {
    guard let d = ISO8601DateFormatter().date(from: s) else { fatalError("bozuk tarih: \(s)") }
    return d
}

func eczane(
    _ ad: String = "Deneme Eczanesi", adres: String = "Sağlık Mah. Tuna Cad. No:1", konum: Konum? = Konum(enlem: 39.92, boylam: 32.85),
    baslangic: String = "2026-12-29T19:00:00+03:00", bitis: String = "2026-12-30T08:30:00+03:00",
    il: String = "ankara", ilce: String = "Çankaya", tel: String? = "+903120001753"
) -> Eczane {
    Eczane(il: il, ilce: ilce, ad: ad, adres: adres, tel: tel, konum: konum, baslangic: an(baslangic), bitis: an(bitis))
}

func liste(_ e: Eczane...) -> Liste { Liste(olusturuldu: an("2026-12-29T22:00:00+03:00"), iller: [], eczaneler: e) }

let kizilay = Konum(enlem: 39.9208, boylam: 32.8541)

private final class Isaret {}

/// Android testlerinin kullandığı örnek liste.
func ornekVeri() throws -> Data {
    let u = try XCTUnwrap(Bundle(for: Isaret.self).url(forResource: "ornek", withExtension: "json"))
    return try Data(contentsOf: u)
}
