import XCTest
@testable import NobetciEczane

final class TercihlerTest: XCTestCase {
    private func yer(_ ad: String, _ tur: YerTuru = .mahalle, _ ilce: String? = "Çankaya") -> Yer {
        Yer(tur: tur, ad: ad, ilce: ilce, il: "Ankara", merkez: Konum(enlem: 39.891, boylam: 32.703), kutu: Kutu(guney: 39.884, bati: 32.694, kuzey: 39.898, dogu: 32.712))
    }

    func testYazilanYerAynenOkunur() {
        let l = [yer("Ümitköy"), yer("Çankaya", .ilce, nil)]
        XCTAssertEqual(yerleriOku(yerleriYaz(l)), l)
    }

    func testEnCokUcFarkliYerSaklanir() {
        let (a, b, c, d) = (yer("A"), yer("B"), yer("C"), yer("D"))
        XCTAssertEqual(yerleriOku(yerleriYaz([d, a, b, a, c])), [d, a, b])
    }

    func testBozukYaziBosListedir() {
        for b in [nil, "", "{", "[{}]", #"[{"tur":"KITA"}]"#] as [String?] { XCTAssertEqual(yerleriOku(b), []) }
    }

    func testSecimlerSaklanir() throws {
        let ad = "test-" + UUID().uuidString
        let kayit = try XCTUnwrap(UserDefaults(suiteName: ad))
        defer { kayit.removePersistentDomain(forName: ad) }
        let t = Tercihler(kayit)
        XCTAssertTrue(t.aracla, "açık gelir")
        XCTAssertNil(t.seciliYer)
        t.aracla = false
        t.seciliYer = yer("Ümitköy")
        XCTAssertFalse(Tercihler(kayit).aracla)
        XCTAssertEqual(Tercihler(kayit).seciliYer?.ad, "Ümitköy")
        t.seciliYer = nil
        XCTAssertNil(Tercihler(kayit).seciliYer)
    }
}
