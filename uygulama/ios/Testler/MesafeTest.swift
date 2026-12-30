import XCTest
@testable import NobetciEczane

final class MesafeTest: XCTestCase {
    func testHaversine() {
        XCTAssertEqual(uzaklik(kizilay, kizilay), 0)
        XCTAssertEqual(uzaklik(Konum(enlem: 39, boylam: 32), Konum(enlem: 40, boylam: 32)), 111.195, accuracy: 0.01)
        XCTAssertEqual(uzaklik(kizilay, Konum(enlem: 41.0082, boylam: 28.9784)), 350, accuracy: 5)
    }

    func testYakindanUzagaKonumsuzlarSondaAdaGore() throws {
        let uzak = eczane("Uzak", konum: Konum(enlem: 39.99, boylam: 32.85))
        let yakin = eczane("Yakın", konum: Konum(enlem: 39.921, boylam: 32.854))
        let z = eczane("Zambak", konum: nil)
        let c = eczane("Çiçek", konum: nil)
        let d = eczane("Defne", konum: nil)
        let s = yakinlar([z, uzak, d, yakin, c], kizilay)
        XCTAssertEqual(s.map { $0.eczane }, [yakin, uzak, c, d, z])
        XCTAssertLessThan(try XCTUnwrap(s[0].km), 0.1)
        XCTAssertNil(s[2].km)
    }

    func testBaslangicNoktasiYoksaHepsiAdaGoreKmsiz() {
        let s = yakinlar([eczane("Şifa"), eczane("Sağlık"), eczane("Işık"), eczane("İpek")], nil)
        XCTAssertEqual(s.map { $0.eczane.ad }, ["Işık", "İpek", "Sağlık", "Şifa"])
        XCTAssertTrue(s.allSatisfy { $0.km == nil })
    }

    func testEsitlerinYeriDegismez() {
        let l = [(1, "a"), (0, "b"), (1, "c"), (0, "d")]
        XCTAssertEqual(l.kararliSirali { karsilastir($0.0, $1.0) }.map { $0.1 }, ["b", "d", "a", "c"])
    }
}
