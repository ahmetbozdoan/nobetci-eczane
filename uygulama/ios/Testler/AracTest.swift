import XCTest
@testable import NobetciEczane

final class AracTest: XCTestCase {
    /// Kızılay'ın `km` kuzeyinde bir yer.
    private func kuzey(_ km: Double) -> Konum { Konum(enlem: kizilay.enlem + km / 111.195, boylam: kizilay.boylam) }
    private func yakin(_ ad: String, _ km: Double) -> Yakin { Yakin(eczane(ad, konum: kuzey(km)), km: uzaklik(kizilay, kuzey(km))) }
    private func adlar(_ l: [Yakin]) -> [String] { l.map { $0.eczane.ad } }

    // --- Sıra ---

    func testAracSirasiKusUcusunuDegistirir() throws {
        let l = [yakin("A", 0.7), yakin("B", 0.9)].yollu([kuzey(0.7): Yol(km: 2.3, saniye: 300), kuzey(0.9): Yol(km: 1.8, saniye: 170)])
        XCTAssertEqual(adlar(l), ["B", "A"])
        XCTAssertEqual(l[0].gosterilen, 1.8)
        XCTAssertEqual(try XCTUnwrap(l[0].km), 0.9, accuracy: 1e-3)
    }

    func testYakinlarSonraAracSonraKusUcusu() {
        let konumsuz = Yakin(eczane("Konumsuz", konum: nil), km: nil)
        let yol = [kuzey(0.3): Yol(km: 1.1, saniye: 200), kuzey(0.7): Yol(km: 4, saniye: 600), kuzey(0.9): Yol(km: 1.8, saniye: 170)]
        let l = [yakin("Yürüme", 0.3), yakin("C", 0.6), yakin("A", 0.7), yakin("B", 0.9), yakin("D", 5), konumsuz].yollu(yol)
        XCTAssertEqual(adlar(l), ["Yürüme", "B", "A", "C", "D", "Konumsuz"])
        XCTAssertNil(l[0].yol, "500 metreden yakın eczane araçla gösterilmez")
    }

    func testBesYuzMetreSiniri() throws {
        let e = eczane()
        let yol = [try XCTUnwrap(e.konum): Yol(km: 1, saniye: 60)]
        XCTAssertNil([Yakin(e, km: 0.499)].yollu(yol)[0].yol)
        XCTAssertNotNil([Yakin(e, km: 0.5)].yollu(yol)[0].yol)
    }

    func testYolYoksaListeAynen() throws {
        let l = [yakin("A", 0.7), yakin("B", 0.9)]
        XCTAssertEqual(l.yollu([:]), l)
        // Km'siz liste (ilçe) mahalle sırasını korur.
        let kmsiz = [Yakin(eczane("Z"), km: nil), Yakin(eczane("A"), km: nil)]
        XCTAssertEqual(kmsiz.yollu([try XCTUnwrap(eczane().konum): Yol(km: 1, saniye: 60)]), kmsiz)
    }

    func testEnYakinlarKusUcusunaGoreSecilirSiraKorunur() {
        var a = yakin("A", 0.7)
        a.yol = Yol(km: 2.3, saniye: 300)
        // 30'un dışından seçilip yolu öğrenilen eczane en yakınların arasına girmez.
        var uzak = yakin("Uzak", 20)
        uzak.yol = Yol(km: 25, saniye: 1500)
        XCTAssertEqual(adlar([a, uzak, yakin("B", 0.9)].enYakinlar(2)), ["A", "B"])
        XCTAssertTrue([a].enYakinlar(0).isEmpty)
    }

    // --- Önbellek ve istek düzeni ---

    private let d = YolDefteri()
    private var hedefler: [Yakin] { [yakin("A", 0.7), yakin("B", 0.9)] }
    private func yollar(_ n: Int, _ km: Double = 3) -> [Yol?] { [Yol?](repeating: Yol(km: km, saniye: 300), count: n) }

    func testBirKezSorulur() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        XCTAssertEqual(i.hedefler, [kuzey(0.7), kuzey(0.9)])
        XCTAssertEqual(d.bekle(0), 0)
        d.basladi(0, 2)
        XCTAssertNil(d.bekle(5000), "aynı anda tek istek")
        d.geldi(i, [Yol(km: 2.3, saniye: 300), nil])
        XCTAssertEqual(Set(d.yollar(kizilay).keys), [kuzey(0.7)])
        XCTAssertNil(d.istek(kizilay, hedefler, secili: nil), "yolu bulunamayan da yeniden sorulmaz")
    }

    func testIkiYuzMetredenAzOynayanBasvuruYeniIstekAtmaz() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0)
        d.geldi(i, yollar(2))
        XCTAssertNil(d.istek(kuzey(0.199), hedefler, secili: nil))
        XCTAssertEqual(d.yollar(kuzey(0.199)).count, 2)
        XCTAssertNotNil(d.istek(kuzey(0.201), hedefler, secili: nil))
        XCTAssertTrue(d.yollar(kuzey(0.201)).isEmpty)
    }

    func testEskiBasvurununYanitiYenisineKarismaz() throws {
        let eski = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0)
        d.geldi(eski, yollar(2))
        XCTAssertTrue(d.yollar(kuzey(5)).isEmpty)
        XCTAssertNil(d.istek(kizilay, hedefler, secili: nil), "geri dönülünce yeniden sorulmaz")
    }

    func testEnCokOtuzHedefVeSecilenOnde() throws {
        let cok = (0..<40).map { yakin("E\($0)", 1 + Double($0)) }
        let i = try XCTUnwrap(d.istek(kizilay, cok, secili: cok[35].eczane.konum))
        XCTAssertEqual(i.hedefler.count, 31)
        XCTAssertEqual(i.hedefler.first, cok[35].eczane.konum)
        XCTAssertEqual(try XCTUnwrap(d.istek(kizilay, cok, secili: nil, enCok: 10)).hedefler.count, 10)
        d.basladi(0)
        d.geldi(i, yollar(31, 60))
        XCTAssertNil(d.istek(kizilay, cok, secili: cok[5].eczane.konum))
        XCTAssertEqual(try XCTUnwrap(d.istek(kizilay, cok, secili: cok[36].eczane.konum)).hedefler, [try XCTUnwrap(cok[36].eczane.konum)])
    }

    func testBolumlerHalindeSorulur() throws {
        let cok = (0..<25).map { yakin("E\($0)", 1 + Double($0)) }
        let ilk = try XCTUnwrap(d.istek(kizilay, cok, secili: nil)).ilk(10)
        d.basladi(0, 10)
        d.geldi(ilk, yollar(10, 60))
        let kalan = try XCTUnwrap(d.istek(kizilay, cok, secili: nil))
        XCTAssertEqual(kalan.hedefler.count, 15)
        XCTAssertTrue(Set(kalan.hedefler).isDisjoint(with: ilk.hedefler))
    }

    func testKonumsuzVeCokYakinSorulmaz() {
        XCTAssertNil(d.istek(kizilay, [Yakin(eczane(konum: nil), km: nil), yakin("Yürüme", 0.2)], secili: nil))
        XCTAssertNil(d.istek(kizilay, [], secili: kuzey(0.2)))
    }

    func testKusUcusundanKisaYolYokSayilir() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0)
        d.geldi(i, [Yol(km: 0.7 * 0.89, saniye: 60), Yol(km: 0.9 * 0.91, saniye: 60)])
        XCTAssertEqual(Set(d.yollar(kizilay).keys), [kuzey(0.9)])
    }

    func testDakikalikSinirAsilmaz() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0, 30)
        d.geldi(i, yollar(2))
        XCTAssertEqual(d.kalan(1000), 15)
        XCTAssertEqual(d.bekle(1000, 15), 0)
        XCTAssertEqual(d.bekle(1000, 16), 59_000)
        d.basladi(20_000, 15)
        d.geldi(i, yollar(2))
        XCTAssertEqual(d.kalan(20_000), 0)
        XCTAssertEqual(d.bekle(59_999, 10), 1)
        XCTAssertEqual(d.bekle(60_000, 10), 0)
        XCTAssertEqual(d.kalan(80_000), 45)
    }

    func testHataSonrasiSusma() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0)
        d.olmadi(0)
        XCTAssertEqual(d.bekle(0), 60_000)
        // Art arda hatada ara uzar, başarı sıfırlar.
        d.basladi(100_000)
        d.olmadi(100_000)
        XCTAssertEqual(d.bekle(100_000), 120_000)
        for _ in 0..<10 { d.basladi(200_000); d.olmadi(200_000) }
        XCTAssertEqual(d.bekle(200_000), 960_000)
        d.basladi(200_000)
        d.geldi(i, yollar(2))
        d.basladi(200_000)
        d.olmadi(200_000)
        XCTAssertEqual(d.bekle(200_000), 60_000)
        XCTAssertEqual(d.bekle(260_000), 0)
    }

    func testYaridaKalanIstegingelenleriSaklanir() throws {
        let i = try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil))
        d.basladi(0, 2)
        d.olmadi(0, i, gelen: [Yol(km: 2.3, saniye: 300)])
        XCTAssertEqual(Set(d.yollar(kizilay).keys), [kuzey(0.7)])
        XCTAssertEqual(try XCTUnwrap(d.istek(kizilay, hedefler, secili: nil)).hedefler, [kuzey(0.9)])
    }

    // --- Yazı ---

    func testSureYukariYuvarlanir() {
        let l: [(Double, String)] = [(0, "1 dk"), (59, "1 dk"), (60, "1 dk"), (60.1, "2 dk"), (170, "3 dk"), (3540, "59 dk"), (3541, "1 sa"), (3900, "1 sa 5 dk"), (7200, "2 sa")]
        for (s, y) in l { XCTAssertEqual(Yazi.sure(s), y) }
        XCTAssertEqual(Yazi.sureOkunur(3900), "1 saat 5 dakika")
        XCTAssertEqual(Yazi.sureOkunur(170), "3 dakika")
    }

    func testUzaklikHepNeyeGoreOldugunuSoyler() {
        var y = yakin("A", 0.7)
        XCTAssertEqual(Yazilar.kmSozu(y), "km kuş uçuşu")
        XCTAssertEqual(Yazilar.uzaklik(y), "0,7 km kuş uçuşu")
        XCTAssertEqual(Yazilar.okunur(y), "0,7 kilometre kuş uçuşu")
        y.yol = Yol(km: 1.8, saniye: 170)
        XCTAssertEqual(Yazilar.kmSozu(y), "km, araçla\u{00a0}3\u{00a0}dk")
        XCTAssertEqual(Yazilar.uzaklik(y), "1,8 km, araçla\u{00a0}3 dk")
        XCTAssertEqual(Yazilar.okunur(y), "araçla 1,8 kilometre, 3 dakika")
    }
}
