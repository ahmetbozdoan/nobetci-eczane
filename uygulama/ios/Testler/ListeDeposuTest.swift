import XCTest
@testable import NobetciEczane

private struct AgYok: Error {}

/// Sahte sunucu: adresin yoluna göre yanıt verir, gelen istekleri saklar.
private final class SahteSunucu: URLProtocol {
    static let kilit = NSLock()
    static var gelenler: [URLRequest] = []
    static var govde = Data()

    static func sifirla(_ g: Data) { kilit.lock(); gelenler = []; govde = g; kilit.unlock() }
    static func istekler() -> [URLRequest] { kilit.lock(); defer { kilit.unlock() }; return gelenler }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let u = request.url else { return }
        SahteSunucu.kilit.lock()
        SahteSunucu.gelenler.append(request)
        let g = SahteSunucu.govde
        SahteSunucu.kilit.unlock()
        var kod = 200
        var baslik = ["Last-Modified": T1]
        switch u.lastPathComponent {
        case "hata": kod = 503
        case "yasak": kod = 403
        case "tasindi": kod = 302; baslik = ["Location": "https://baska.invalid/tum.json"]
        default: if request.value(forHTTPHeaderField: "If-Modified-Since") == T1 { kod = 304 }
        }
        guard let y = HTTPURLResponse(url: u, statusCode: kod, httpVersion: "HTTP/1.1", headerFields: baslik) else { return }
        if kod == 302, let yeni = URL(string: "https://baska.invalid/tum.json") {
            var r = request
            r.url = yeni
            client?.urlProtocol(self, wasRedirectedTo: r, redirectResponse: y)
        }
        client?.urlProtocol(self, didReceive: y, cacheStoragePolicy: .notAllowed)
        if kod == 200 { client?.urlProtocol(self, didLoad: g) }
        client?.urlProtocolDidFinishLoading(self)
    }
}

private let T1 = "Tue, 29 Dec 2026 19:08:11 GMT"
private let T2 = "Wed, 30 Dec 2026 04:10:00 GMT"

final class ListeDeposuTest: XCTestCase {
    private var klasor = URL(fileURLWithPath: NSTemporaryDirectory())

    override func setUpWithError() throws {
        klasor = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: klasor) }

    private func json(_ ad: String) -> Data {
        Data(#"{"olusturuldu":"2026-12-29T22:00:00+03:00","iller":[],"eczaneler":[{"il":"ankara","ilce":"Çankaya","ad":"\#(ad)","adres":"A","tel":null,"enlem":null,"boylam":null,"baslangic":"2026-12-29T19:00:00+03:00","bitis":"2026-12-30T08:30:00+03:00"}]}"#.utf8)
    }
    private func depo(_ indir: @escaping ListeDeposu.Indir) -> ListeDeposu { ListeDeposu(klasor: klasor, indir: indir) }
    private func depo(_ y: Yanit) -> ListeDeposu { depo { _ in y } }
    private func ad(_ d: ListeDurumu) -> String? { d.hazirListe?.liste.eczaneler.first?.ad }
    private func simdiMi(_ d: Date?) -> Bool { d.map { abs($0.timeIntervalSinceNow) < 60 } ?? false }

    func testIlkAcilistaListeYok() {
        XCTAssertEqual(depo { _ in XCTFail("çağrılmamalı"); return .hata }.yerel(), .yok)
        XCTAssertEqual(depo { _ in throw AgYok() }.yenile(), .yok, "uçak kipi")
        XCTAssertEqual(depo(.hata).yenile(), .yok)
    }

    func testYeniListeSaklanirVeInternetsizOkunur() {
        let v = depo(.yeni(govde: json("Şifa"), tarih: T1)).yenile().hazirListe
        XCTAssertEqual(v?.taze, true)
        XCTAssertTrue(simdiMi(v?.indirildi))
        let y = depo { _ in throw AgYok() }
        for d in [y.yerel(), y.yenile()] {
            XCTAssertEqual(ad(d), "Şifa")
            XCTAssertEqual(d.hazirListe?.taze, false)
            XCTAssertTrue(simdiMi(d.hazirListe?.indirildi), "indirme anı saklanır")
        }
    }

    func testBozukYanitSaglamDosyayiEzmez() {
        _ = depo(.yeni(govde: json("Sağlam"), tarih: T1)).yenile()
        for b in [Data(), Data("<html>".utf8), Data(json("Yarım").dropLast(20)), Data("{}".utf8)] {
            let d = depo(.yeni(govde: b, tarih: T2)).yenile()
            XCTAssertEqual(ad(d), "Sağlam")
            XCTAssertEqual(d.hazirListe?.taze, false)
        }
        var giden: String?
        _ = depo { giden = $0; return .hata }.yenile()
        XCTAssertEqual(giden, T1, "bozuk yanıtın tarihi saklanmaz")
    }

    func testDegismeyenListeYenidenInmez() throws {
        _ = depo(.yeni(govde: json("Aynı"), tarih: T1)).yenile()
        try Data("\(Date().timeIntervalSince1970 - 7200)".utf8).write(to: klasor.appendingPathComponent("liste.an"))
        XCTAssertFalse(simdiMi(depo(.hata).yerel().hazirListe?.indirildi))
        let d = depo { XCTAssertEqual($0, T1); return .degismedi }.yenile()
        XCTAssertEqual(ad(d), "Aynı")
        XCTAssertEqual(d.hazirListe?.taze, true, "sunucu doğruladı")
        XCTAssertTrue(simdiMi(d.hazirListe?.indirildi))
        XCTAssertTrue(simdiMi(depo(.hata).yerel().hazirListe?.indirildi), "doğrulama zamanı kalıcı")
    }

    func testDosyaBozulmussaTarihGonderilmezVeYenidenIner() throws {
        _ = depo(.yeni(govde: json("Eski"), tarih: T1)).yenile()
        try Data("{yarım".utf8).write(to: klasor.appendingPathComponent("liste.json"))
        let yeni = json("Yeni")
        let d = depo { XCTAssertNil($0); return .yeni(govde: yeni, tarih: T1) }
        XCTAssertEqual(d.yerel(), .yok)
        XCTAssertEqual(ad(d.yenile()), "Yeni")
    }

    func testTarihsizYanitEskiTarihiSiler() {
        _ = depo(.yeni(govde: json("Bir"), tarih: T1)).yenile()
        _ = depo(.yeni(govde: json("İki"), tarih: nil)).yenile()
        XCTAssertEqual(ad(depo { XCTAssertNil($0); return .hata }.yenile()), "İki")
    }

    func testKlasorYazilamazsaDaListeGosterilir() throws {
        let engel = klasor.appendingPathComponent("dosya")
        try Data("x".utf8).write(to: engel)
        let g = json("Bellek")
        XCTAssertEqual(ad(ListeDeposu(klasor: engel) { _ in .yeni(govde: g, tarih: T1) }.yenile()), "Bellek")
    }

    func testIndirmeSurerkenYerelBeklemez() {
        _ = depo(.yeni(govde: json("Eldeki"), tarih: T1)).yenile()
        let basladi = DispatchSemaphore(value: 0)
        let birak = DispatchSemaphore(value: 0)
        let d = depo { _ in basladi.signal(); _ = birak.wait(timeout: .now() + 10); return .hata }
        let bitti = expectation(description: "yenileme bitti")
        DispatchQueue.global().async { _ = d.yenile(); bitti.fulfill() }
        XCTAssertEqual(basladi.wait(timeout: .now() + 5), .success)
        let okundu = expectation(description: "yerel okundu")
        DispatchQueue.global().async { if self.ad(d.yerel()) == "Eldeki" { okundu.fulfill() } }
        wait(for: [okundu], timeout: 2)
        birak.signal()
        wait(for: [bitti], timeout: 5)
    }

    // --- Ağ ---

    private func ag(_ yol: String, _ anahtar: String = "deneme") -> ListeDeposu.Indir {
        agdanIndir("https://ornek.invalid/" + yol, anahtar: anahtar, siniflar: [SahteSunucu.self])
    }

    func testAgdanIndirme() throws {
        SahteSunucu.sifirla(json("Ağ"))
        XCTAssertEqual(try ag("tum.json")(nil), .yeni(govde: json("Ağ"), tarih: T1))
        XCTAssertEqual(SahteSunucu.istekler().last?.value(forHTTPHeaderField: "X-Nobet-Anahtar"), "deneme")
        XCTAssertEqual(try ag("tum.json")(T1), .degismedi)
        XCTAssertEqual(try ag("hata")(nil), .hata)
    }

    func testYonlendirmeIzlenmez() throws {
        SahteSunucu.sifirla(json("Ağ"))
        XCTAssertEqual(try ag("tasindi")(nil), .hata)
        XCTAssertFalse(SahteSunucu.istekler().contains { $0.url?.host == "baska.invalid" }, "anahtar başka adrese taşınmaz")
    }

    func testAnahtarKabulEdilmezseEldekiListeKalir() {
        SahteSunucu.sifirla(json("Ağ"))
        XCTAssertEqual(depo(ag("yasak", "yanlis")).yenile(), .yok)
        _ = depo(.yeni(govde: json("Sağlam"), tarih: T1)).yenile()
        let d = depo(ag("yasak", "yanlis")).yenile()
        XCTAssertEqual(ad(d), "Sağlam")
        XCTAssertEqual(d.hazirListe?.taze, false)
    }

    func testAnahtarsizIstekAtilmaz() throws {
        SahteSunucu.sifirla(json("Ağ"))
        XCTAssertEqual(try ag("tum.json", "")(nil), .hata)
        XCTAssertTrue(SahteSunucu.istekler().isEmpty)
    }
}
