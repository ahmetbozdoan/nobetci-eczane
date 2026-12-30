import XCTest
@testable import NobetciEczane

final class YerlerTest: XCTestCase {
    private static let hazir = try? Yerler.paketten()
    private let kadikoy = Konum(enlem: 40.9903, boylam: 29.0290)

    private func yerler() throws -> Yerler { try XCTUnwrap(YerlerTest.hazir) }
    private func yol(_ y: Yer) -> String { [y.ad, y.ilce, y.il].compactMap { $0 }.joined(separator: "/") }
    private func ilk(_ m: String, _ k: Konum? = nil) throws -> Yer { try XCTUnwrap(yerler().ara(m, k).first, m) }
    private func il(_ ad: String) throws -> Yer { try XCTUnwrap(yerler().iller().first { $0.ad == ad }) }
    private func ilce(_ il: String, _ ad: String) throws -> Yer { try XCTUnwrap(yerler().ilceler(il).first { $0.ad == ad }) }

    func testIlIlceMahalleInilir() throws {
        let y = try yerler()
        XCTAssertEqual(y.iller().count, 81)
        XCTAssertEqual(y.iller().first?.ad, "Adana")
        let ankara = try il("Ankara")
        XCTAssertEqual(ankara.tur, .il)
        XCTAssertNil(ankara.ilce)
        XCTAssertTrue(ankara.kutu.icerir(kizilay))
        XCTAssertEqual(y.iller().map { y.ilceler($0.ad).count }.reduce(0, +), 973)
        let cankaya = try ilce("Ankara", "Çankaya")
        XCTAssertEqual(cankaya.tur, .ilce)
        XCTAssertTrue(cankaya.kutu.icerir(cankaya.merkez))
        let m = y.mahalleler("Ankara", "Çankaya")
        XCTAssertGreaterThan(m.count, 100)
        XCTAssertTrue(m.allSatisfy { $0.tur == .mahalle && $0.ilce == "Çankaya" && $0.il == "Ankara" })
        let umitkoy = try XCTUnwrap(m.first { $0.ad == "Ümitköy" })
        XCTAssertLessThan(uzaklik(umitkoy.merkez, Konum(enlem: 39.89, boylam: 32.70)), 5)
        XCTAssertTrue(umitkoy.kutu.icerir(umitkoy.merkez))
        XCTAssertTrue(y.ilceler("Yok").isEmpty && y.mahalleler("Ankara", "Yok").isEmpty)
    }

    func testIlMerkeziMerkezIlcededir() throws {
        XCTAssertLessThan(uzaklik(try il("Bolu").merkez, Konum(enlem: 40.735, boylam: 31.61)), 15)
    }

    func testAdsizMahalleGosterilmez() throws {
        let y = try yerler()
        XCTAssertFalse(y.ilceler("Adana").flatMap { y.mahalleler("Adana", $0.ad) }.contains { Yazi.sade($0.ad) == "mahalle" })
    }

    func testTurkceKarakterFarkiOnemsiz() throws {
        for m in ["umitkoy", "ÜMİTKÖY", "Ümitköy", " ümitköy "] {
            XCTAssertEqual(yol(try ilk(m)), "Ümitköy/Çankaya/Ankara", m)
            XCTAssertEqual(yol(try ilk(m, kizilay)), "Ümitköy/Çankaya/Ankara", m)
        }
        XCTAssertEqual(yol(try ilk("ığdır")), "Iğdır/Iğdır")
        XCTAssertEqual(try ilk("IGDIR").tur, .il)
    }

    func testAyniAdliYerlerdeYakinOlanOnce() throws {
        XCTAssertEqual(yol(try ilk("maltepe", kizilay)), "Maltepe/Çankaya/Ankara")
        let y = try ilk("maltepe", kadikoy)
        XCTAssertEqual(yol(y), "Maltepe/İstanbul")
        XCTAssertEqual(y.tur, .ilce)
        // Yakında tam adlı mahalle yoksa ilçe öndedir.
        XCTAssertEqual(try ilk("maltepe").tur, .ilce)
    }

    func testIlVeIlceMahalledenOnce() throws {
        XCTAssertEqual(yol(try ilk("ank", kadikoy)), "Ankara/Ankara")
        XCTAssertEqual(try ilk("cankaya", kizilay).tur, .ilce)
    }

    func testIkiSozcukIlceVeMahalleBirlikte() throws {
        let r = try yerler().ara("cankaya bahce", nil)
        XCTAssertTrue(!r.isEmpty && r.allSatisfy { Yazi.sade($0.ad).contains("bahce") })
        XCTAssertEqual(r.first.map { yol($0) }, "Bahçelievler/Çankaya/Ankara")
        XCTAssertEqual(yol(try ilk("bahce cankaya")), "Bahçelievler/Çankaya/Ankara")
        XCTAssertEqual(yol(try ilk("ankara çankaya")), "Çankaya/Ankara")
        XCTAssertEqual(yol(try ilk("ümitköy mahallesi")), "Ümitköy/Çankaya/Ankara")
    }

    func testSiraTamBastanSozcukIceren() throws {
        let y = try Yerler("İl\tİlçe\t0,0,1000,1000\tAbahçe|Bahçe|Bahçeli|Yeni Bahçe\t10,10,20,20,30,30,40,40")
        XCTAssertEqual(y.ara("bahçe", nil).map { $0.ad }, ["Bahçe", "Bahçeli", "Yeni Bahçe", "Abahçe"])
        XCTAssertThrowsError(try Yerler("İl\tİlçe\t0,0,1000,1000\tA|B\t10,10"))
    }

    func testSinirVeBosArama() throws {
        let y = try yerler()
        XCTAssertEqual(y.ara("a", kizilay).count, 30)
        XCTAssertEqual(y.ara("yeni", kizilay, sinir: 5).count, 5)
        XCTAssertEqual(y.ara("yeni", kizilay, sinir: 5), Array(y.ara("yeni", kizilay).prefix(5)))
        for m in ["", "  ", "...", "qqqq"] { XCTAssertTrue(y.ara(m, nil).isEmpty) }
    }

    func testEnYakin() throws {
        let y = try XCTUnwrap(yerler().enYakin(kizilay))
        XCTAssertEqual(y.ilce, "Çankaya")
        XCTAssertEqual(y.il, "Ankara")
        XCTAssertEqual(y.tur, .mahalle)
        XCTAssertNil(try yerler().enYakin(Konum(enlem: 52.5, boylam: 13.4)), "Berlin")
    }

    func testEczaneIlceyeBaglanir() throws {
        let y = try yerler()
        let l = try Liste.oku(ornekVeri()).eczaneler
        let cankaya = try ilce("Ankara", "Çankaya")
        XCTAssertEqual(l.filter { cankaya.icerir($0) }.count, l.filter { $0.il == "ankara" && $0.ilce == "Çankaya" }.count)
        // Kaynak "Merkez" der, yer listesi "Bolu Merkez".
        let bolu = try ilce("Bolu", "Bolu Merkez")
        XCTAssertTrue(bolu.icerir(eczane(il: "bolu", ilce: "Merkez")))
        XCTAssertTrue(try il("Bolu").icerir(eczane(il: "bolu", ilce: "Merkez")))
        XCTAssertFalse(bolu.icerir(eczane(il: "bolu", ilce: "Mengen")))
        XCTAssertFalse(bolu.icerir(eczane(il: "duzce", ilce: "Merkez")))
        // KKTC dışındaki her eczanenin ilçesi listede bulunur.
        let ilceler = y.iller().flatMap { y.ilceler($0.ad) }
        for e in l where e.il != "kktc" { XCTAssertEqual(ilceler.filter { $0.icerir(e) }.count, 1, "\(e.il)/\(e.ilce)") }
    }

    func testAramaEkraniSatirlari() throws {
        let y = try yerler()
        func ac(_ aranan: String, _ yol: [Yer] = [], ilSecilir: Bool = true) -> [AramaSatiri.Tur] {
            AramaSatirlari.hazirla(y, aranan: aranan, yol: yol, yakin: kizilay, son: [], nobetciler: [eczane()], ilSecilir: ilSecilir).map { $0.tur }
        }
        func ad(_ t: AramaSatiri.Tur?) -> String? { if case .yer(_, let ad, _, _, _, _)? = t { return ad }; return nil }
        let iller = ac("")
        XCTAssertEqual(iller.first, .burasi)
        XCTAssertEqual(ad(iller[2]), "Ankara", "kişinin ili en üstte")
        XCTAssertEqual(ad(iller.last), "KKTC")
        XCTAssertEqual(iller.count, 84)
        XCTAssertEqual(ad(ac("kktc").first), "KKTC")
        XCTAssertEqual(ac("qqqq"), [.yazi(Yazilar.yerBulunamadi)])
        let ankara = try il("Ankara")
        XCTAssertEqual(ad(ac("", [ankara])[1]), "Ankara ilinin tamamı")
        XCTAssertNotEqual(ad(ac("", [ankara], ilSecilir: false)[1]), "Ankara ilinin tamamı")
        XCTAssertEqual(ad(ac("", [ankara, try ilce("Ankara", "Çankaya")])[1]), "Çankaya ilçesinin tamamı")
    }

    func testAramaHizli() throws {
        let y = try yerler()
        for s in ["a", "yeni", "umitkoy", "maltepe", "cankaya bahce", "qqqq"] {
            // Ortanca alınır: yüklü makinede tek ölçüm yanıltır.
            let ms = (0..<9).map { _ -> Double in
                let t = DispatchTime.now().uptimeNanoseconds
                _ = y.ara(s, kizilay)
                return Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6
            }.sorted()[4]
            print("OLCUM arama '\(s)' \(ms) ms")
            XCTAssertLessThan(ms, 250, s)
        }
    }
}
