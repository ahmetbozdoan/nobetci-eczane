import XCTest
@testable import NobetciEczane

final class DurumTest: XCTestCase {
    private let gece = an("2026-12-29T22:00:00+03:00")
    private let ogle = an("2026-12-29T14:00:00+03:00")
    private let konya = eczane("Konya", konum: Konum(enlem: 37.87, boylam: 32.48), baslangic: "2026-12-29T08:00:00+03:00", il: "konya")
    private let biten = eczane("Biten", baslangic: "2026-12-28T19:00:00+03:00", bitis: "2026-12-29T08:30:00+03:00")

    private func acik(_ d: AnaDurum) -> [Yakin]? { if case .acik(let l, _) = d { return l }; return nil }
    private func disinda(_ d: AnaDurum) -> Bool? { if case .acik(_, let v) = d { return v }; return nil }
    private func baslayacak(_ d: AnaDurum) -> [Yakin]? { if case .baslayacak(let l) = d { return l }; return nil }

    private func ankara() -> Liste {
        Liste(olusturuldu: gece, iller: [IlDurumu(kod: "ankara", ad: "Ankara", varMi: true, guncellendi: an("2026-12-28T17:30:00+03:00"))], eczaneler: [biten, konya])
    }

    func testAcikOlanlarYakindanUzaga() {
        let d = liste(eczane("Uzak", konum: Konum(enlem: 39.99, boylam: 32.85)), eczane("Yakın")).anaDurum(gece, nereden: kizilay, yer: nil, ilKodu: nil)
        XCTAssertEqual(acik(d)?.map { $0.eczane.ad }, ["Yakın", "Uzak"])
    }

    func testGunduzYakindakiBaslayacakNobetGosterilir() {
        // Konya'daki 24 saatlik nöbet, Ankara'daki kişiye "en yakın açık" diye gösterilmez.
        let d = liste(eczane("Akşamcı"), konya).anaDurum(ogle, nereden: kizilay, yer: nil, ilKodu: nil)
        XCTAssertEqual(baslayacak(d)?.first?.eczane.ad, "Akşamcı")
    }

    func testUzaktakiAcikYakindaBaslayacakYoksaGosterilir() {
        XCTAssertNotNil(acik(liste(konya).anaDurum(ogle, nereden: kizilay, yer: nil, ilKodu: nil)))
    }

    func testKendiIlininListesiBittiyseUzaktakiGosterilmez() {
        XCTAssertEqual(ankara().anaDurum(ogle, nereden: kizilay, yer: nil, ilKodu: "ankara"), .listeYok(ListeYok(bekleniyor: true, eDevlet: true)))
        XCTAssertEqual(ankara().anaDurum(an("2026-12-29T19:31:00+03:00"), nereden: kizilay, yer: nil, ilKodu: "ankara"), .listeYok(ListeYok(bekleniyor: false, eDevlet: true)))
    }

    func testIlindenKayitYoksaIlceyeNobetciYokDenmez() {
        func ilce(_ ad: String, _ il: String) -> Yer {
            Yer(tur: .ilce, ad: ad, ilce: nil, il: il, merkez: Konum(enlem: 39.9, boylam: 32.8), kutu: Kutu(guney: 0, bati: 0, kuzey: 0, dogu: 0))
        }
        let l = [eczane()]
        XCTAssertEqual(l.yerdekiSayi(ilce("Çankaya", "Ankara")), 1)
        XCTAssertEqual(l.yerdekiSayi(ilce("Mamak", "Ankara")), 0)
        XCTAssertNil(l.yerdekiSayi(ilce("Erciş", "Van")))
    }

    func testListesiOlmayanIldeKomsuIlinEczanesiGosterilmez() {
        // Gebze'deki eczane Tuzla'ya yakındır; İstanbul'un listesi yokken "en yakın" denirse yanıltır.
        let gebze = eczane("Gebze", konum: Konum(enlem: 40.80, boylam: 29.43), il: "kocaeli")
        let tuzla = Konum(enlem: 40.82, boylam: 29.30)
        let l = Liste(olusturuldu: gece, iller: [IlDurumu(kod: "istanbul", ad: "İstanbul", varMi: false, guncellendi: nil),
                                                 IlDurumu(kod: "kocaeli", ad: "Kocaeli", varMi: true, guncellendi: gece)], eczaneler: [gebze])
        let yok = ListeYok(bekleniyor: false, eDevlet: false, ilKapali: true)
        let yer = Yer(tur: .ilce, ad: "Tuzla", ilce: nil, il: "İstanbul", merkez: tuzla, kutu: Kutu(guney: 40.7, bati: 29.2, kuzey: 40.9, dogu: 29.5))
        XCTAssertTrue(l.ilGerekli(gece, tuzla))
        XCTAssertEqual(l.anaDurum(gece, nereden: tuzla, yer: nil, ilKodu: "istanbul"), .listeYok(yok))
        XCTAssertEqual(l.anaDurum(gece, nereden: nil, yer: yer, ilKodu: nil), .listeYok(yok))
        XCTAssertEqual(l.eksik(gece, yer: tuzla, ilKodu: "istanbul")?.durum, yok)
        XCTAssertNotNil(acik(l.anaDurum(gece, nereden: Konum(enlem: 40.80, boylam: 29.42), yer: nil, ilKodu: "kocaeli")))
    }

    func testKibristaKmsizListe() {
        let lefkosa = Konum(enlem: 35.19, boylam: 33.36)
        let l = liste(eczane("Şifa", konum: nil, il: "kktc", ilce: "Lefkoşa"), eczane("Mersin", konum: Konum(enlem: 36.1, boylam: 33.0), il: "mersin"))
        let d = acik(l.anaDurum(gece, nereden: lefkosa, yer: nil, ilKodu: "kktc"))
        XCTAssertEqual(d?.map { $0.eczane.ad }, ["Şifa"])
        XCTAssertNil(d?.first?.km)
        XCTAssertEqual(liste().anaDurum(gece, nereden: lefkosa, yer: nil, ilKodu: "kktc"), .listeYok(ListeYok(bekleniyor: true, eDevlet: false)))
    }

    func testIlceSecilinceKmYokMahalleSirasi() throws {
        var yer = Yer(tur: .ilce, ad: "Çankaya", ilce: nil, il: "Ankara", merkez: kizilay, kutu: Kutu(guney: 39, bati: 32, kuzey: 40, dogu: 33))
        let l = liste(eczane("A", adres: "Ümit Mah. X Sok."), eczane("B", adres: "Çukurambar Mah. Y Sok."), eczane("C", adres: "Ayrancı Mah. Z Sok."), eczane("D", ilce: "Mamak"))
        let d = l.anaDurum(gece, nereden: nil, yer: yer, ilKodu: nil)
        XCTAssertEqual(acik(d)?.map { $0.eczane.ad }, ["C", "B", "A"])
        XCTAssertTrue(d.eczaneler.allSatisfy { $0.km == nil })
        XCTAssertEqual(disinda(d), false)
        // İlçede nöbetçi yoksa en yakınlar, yine km'siz.
        yer.ad = "Gölbaşı"
        let bos = l.anaDurum(gece, nereden: nil, yer: yer, ilKodu: nil)
        XCTAssertEqual(disinda(bos), true)
        XCTAssertTrue(bos.eczaneler.allSatisfy { $0.km == nil })
    }

    func testMahallesiBilinmeyenSondaDurur() {
        let l = mahalleSirasi([eczane("A", adres: "X Cad. No:1"), eczane("B", adres: "Zafer Mah. Y Sok.")])
        XCTAssertEqual(l.map { $0.eczane.ad }, ["B", "A"])
    }

    func testHaritadaBakilanIlinListesiGelmediyseEksik() {
        let e = ankara().eksik(ogle, yer: kizilay, ilKodu: nil)
        XCTAssertEqual(e?.il, "ankara")
        XCTAssertEqual(e?.durum, ListeYok(bekleniyor: true, eDevlet: true))
        // Konya'nın listesi geldi; orada eczanesiz bir yere bakmak eksik liste değildir.
        XCTAssertNil(ankara().eksik(ogle, yer: Konum(enlem: 37.9, boylam: 32.4), ilKodu: nil))
        XCTAssertNil(liste(eczane("Akşamcı"), konya).eksik(ogle, yer: kizilay, ilKodu: "ankara"))
    }
}
