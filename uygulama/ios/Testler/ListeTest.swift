import XCTest
@testable import NobetciEczane

final class ListeTest: XCTestCase {
    func testGercekVeriOkunur() throws {
        let l = try Liste.oku(ornekVeri())
        XCTAssertEqual(l.olusturuldu, an("2026-12-29T22:08:11+03:00"))
        XCTAssertEqual(l.iller.count, 82)
        XCTAssertTrue(l.iller.allSatisfy { $0.varMi })
        XCTAssertNil(try XCTUnwrap(l.iller.first { $0.kod == "nigde" }).guncellendi, "hiç güncellenmemiş il")
        XCTAssertNotNil(try XCTUnwrap(l.iller.first { $0.kod == "ankara" }).guncellendi)
        let kktc = l.eczaneler.filter { $0.il == "kktc" }
        XCTAssertFalse(kktc.isEmpty)
        XCTAssertTrue(kktc.allSatisfy { $0.konum == nil })
        XCTAssertTrue(l.eczaneler.contains { $0.tel == nil })
    }

    func testYokOlanIl() throws {
        let l = try Liste.oku(Data(#"{"olusturuldu":"2026-12-29T22:00:00+03:00","iller":[{"kod":"x","ad":"X","durum":"yok","guncellendi":null}],"eczaneler":[]}"#.utf8))
        XCTAssertEqual(l.iller.map { $0.varMi }, [false])
    }

    func testBozukVeriHataAtar() throws {
        let ornek = try ornekVeri()
        for b in [Data(), Data("{}".utf8), Data("[]".utf8), Data("<html>404</html>".utf8), Data(ornek.prefix(ornek.count / 2))] {
            XCTAssertThrowsError(try Liste.oku(b))
        }
    }

    private func tek(_ degisen: String, _ yeni: String) -> Data {
        let s = #"{"olusturuldu":"2026-12-29T22:00:00+03:00","iller":[],"eczaneler":[{"il":"ankara","ilce":"Çankaya","ad":"A","adres":"B","tel":null,"enlem":39.9,"boylam":32.8,"baslangic":"2026-12-29T19:00:00+03:00","bitis":"2026-12-30T08:30:00+03:00"}]}"#
        XCTAssertTrue(s.contains(degisen))
        return Data(s.replacingOccurrences(of: degisen, with: yeni).utf8)
    }

    func testTekBozukKayitListeyiGecersizKilar() throws {
        XCTAssertEqual(try Liste.oku(tek("39.9", "39.9")).eczaneler.count, 1)
        // Bitişi belli olmayan nöbet açık gösterilemez.
        XCTAssertThrowsError(try Liste.oku(tek("2026-12-30T08:30:00+03:00", "08:30")))
        XCTAssertThrowsError(try Liste.oku(tek(#""ad":"A","#, "")))
    }

    func testDunyaDisiKonumYokSayilir() throws {
        XCTAssertNil(try Liste.oku(tek("39.9", "399")).eczaneler[0].konum)
        XCTAssertNil(try Liste.oku(tek("32.8", "null")).eczaneler[0].konum)
        XCTAssertNotNil(try Liste.oku(tek("39.9", "39.9")).eczaneler[0].konum)
    }

    func testNobetSinirlari() {
        let l = liste(eczane())
        func acikMi(_ s: String) -> Bool { !l.acik(an(s)).isEmpty }
        XCTAssertFalse(acikMi("2026-12-29T18:59:59+03:00"))
        XCTAssertTrue(acikMi("2026-12-29T19:00:00+03:00"), "tam başlangıç")
        XCTAssertTrue(acikMi("2026-12-30T00:30:00+03:00"), "gece yarısını aşar")
        XCTAssertTrue(acikMi("2026-12-30T08:29:59+03:00"))
        XCTAssertFalse(acikMi("2026-12-30T08:30:00+03:00"), "tam bitiş")
    }

    func testBayramdaGunlercesurenNobetYiliAsar() {
        let l = liste(eczane(baslangic: "2026-12-31T08:30:00+03:00", bitis: "2027-01-02T08:30:00+03:00"))
        XCTAssertTrue(l.acik(an("2026-12-31T08:29:59+03:00")).isEmpty)
        for s in ["2026-12-31T23:59:59+03:00", "2027-01-01T00:00:00+03:00", "2027-01-02T08:29:59+03:00"] { XCTAssertEqual(l.acik(an(s)).count, 1, s) }
        XCTAssertTrue(l.acik(an("2027-01-02T08:30:00+03:00")).isEmpty)
    }

    func testBaslayacaklarErkendenGeceSiralanir() {
        let gec = eczane("Geç", baslangic: "2026-12-29T19:30:00+03:00")
        let erken = eczane("Erken", baslangic: "2026-12-29T18:00:00+03:00")
        let acik = eczane("Açık", baslangic: "2026-12-29T08:00:00+03:00")
        let biten = eczane("Biten", baslangic: "2026-12-28T19:00:00+03:00", bitis: "2026-12-29T08:30:00+03:00")
        let l = liste(gec, erken, acik, biten)
        XCTAssertEqual(l.baslayacak(an("2026-12-29T17:00:00+03:00")), [erken, gec])
        XCTAssertEqual(l.baslayacak(an("2026-12-29T18:00:00+03:00")), [gec])
    }

    func testSonrakiDegisimEnYakinSinirdir() {
        let l = liste(eczane(), eczane(baslangic: "2026-12-29T18:00:00+03:00", bitis: "2026-12-29T23:59:00+03:00"))
        for (simdi, sonra) in [("2026-12-29T17:00:00+03:00", "2026-12-29T18:00:00+03:00"), ("2026-12-29T18:00:00+03:00", "2026-12-29T19:00:00+03:00"),
                               ("2026-12-29T19:00:00+03:00", "2026-12-29T23:59:00+03:00"), ("2026-12-30T01:00:00+03:00", "2026-12-30T08:30:00+03:00")] {
            XCTAssertEqual(l.sonrakiDegisim(an(simdi)), an(sonra))
        }
        XCTAssertNil(l.sonrakiDegisim(an("2026-12-30T08:30:00+03:00")))
    }
}
