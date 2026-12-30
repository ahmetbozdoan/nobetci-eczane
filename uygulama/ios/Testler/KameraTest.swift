import XCTest
@testable import NobetciEczane

final class KameraTest: XCTestCase {
    private let ana = Pencere(411, 914, 50, 112, 361, 250)
    private let a = Konum(enlem: 39.9208, boylam: 32.8541)
    private let b = Konum(enlem: 39.95, boylam: 32.80)
    private let hap = Hap(en: 90, boy: 37)

    func testSigdirilanNoktalarPencereninIcinde() throws {
        let k = try XCTUnwrap(ana.sigdir([a, b]))
        let g = ana.gorunen(k)
        XCTAssertTrue(a.enlem >= g.guney - 1e-9 && a.enlem <= g.kuzey + 1e-9)
        XCTAssertTrue(b.boylam >= g.bati - 1e-9 && b.boylam <= g.dogu + 1e-9)
        XCTAssertEqual(ana.orta(k).boylam, (a.boylam + b.boylam) / 2, accuracy: 1e-6)
        XCTAssertEqual(ana.orta(k).enlem, (a.enlem + b.enlem) / 2, accuracy: 1e-3)
        // Pencere ekranın üstünde olduğu için haritanın ortası daha güneydedir.
        XCTAssertLessThan(k.merkez.enlem, ana.orta(k).enlem)
        XCTAssertNil(ana.sigdir([]))
    }

    func testTekNoktaEnCokYakinlikta() { XCTAssertEqual(ana.sigdir([a], enCok: 15)?.zoom, 15) }

    func testPencereDegisinceAyniYerOrtadaKalir() throws {
        let buyuk = Pencere(411, 914, 0, 100, 411, 500)
        let k = try XCTUnwrap(ana.sigdir([a, b]))
        let yeni = buyuk.ortala(ana.orta(k), k.zoom)
        XCTAssertEqual(buyuk.orta(yeni).enlem, ana.orta(k).enlem, accuracy: 1e-9)
        XCTAssertEqual(buyuk.orta(yeni).boylam, ana.orta(k).boylam, accuracy: 1e-9)
    }

    // --- Bir yerin çevresi ---

    /// `a`'nın kuzeyine ve doğusuna km ile.
    private func yakin(_ kuzey: Double, _ dogu: Double) -> Konum {
        Konum(enlem: a.enlem + kuzey / 111.2, boylam: a.boylam + dogu / (111.2 * cos(radyan(a.enlem))))
    }

    /// Ortada başvuru noktası, en yakının işareti ve hapı bütünüyle pencerede.
    private func denetle(_ c: Cevre, _ k: Konum, satir: UInt = #line) {
        XCTAssertEqual(ana.orta(c.kamera).enlem, a.enlem, accuracy: 1e-9, line: satir)
        XCTAssertEqual(ana.orta(c.kamera).boylam, a.boylam, accuracy: 1e-9, line: satir)
        let n = ana.nokta(c.kamera, k)
        let o = hap.yer(c.yon).kaydir(n.x, n.y)
        XCTAssertTrue(o.sol >= ana.sol - 0.01 && o.sag <= ana.sag + 0.01 && o.ust >= ana.ust - 0.01 && o.alt <= ana.alt + 0.01, "\(c) \(n)", line: satir)
    }

    func testUzaktakiUcuncuMahalleyiUzaklastirmaz() {
        // Ümitköy: en yakın 0,3 km, üçüncü 7,4 km.
        let l = [yakin(0.2, -0.22), yakin(-0.35, 0.3), yakin(5.0, 5.4)]
        let c = ana.cevre(a, l, igne: true, hap: hap)
        denetle(c, l[0])
        XCTAssertTrue(c.kamera.zoom >= MAHALLE_ZOOM && c.kamera.zoom <= EN_YAKIN_ZOOM)
        XCTAssertEqual(ana.cevre(a, Array(l.prefix(2)), igne: true, hap: hap), c)
        // İkinci de kadrajda; onun için biraz uzaklaşılır.
        XCTAssertLessThan(c.kamera.zoom, ana.cevre(a, [l[0]], igne: true, hap: hap).kamera.zoom)
        let n = ana.nokta(c.kamera, l[1])
        XCTAssertTrue(n.x >= ana.sol && n.x <= ana.sag && n.y >= ana.ust && n.y <= ana.alt)
    }

    func testCokYakinBirVeUzakIkiEczane() {
        let l = [yakin(0.03, 0.02), yakin(9, 0), yakin(0, 12)]
        let c = ana.cevre(a, l, igne: false, hap: hap)
        denetle(c, l[0])
        XCTAssertEqual(c.kamera.zoom, EN_YAKIN_ZOOM)
    }

    func testEnYakinUzaktaysaYineKadrajda() {
        let l = [yakin(-40, 25), yakin(60, 0)]
        let c = ana.cevre(a, l, igne: true, hap: hap)
        denetle(c, l[0])
        XCTAssertLessThan(c.kamera.zoom, MAHALLE_ZOOM)
        // İkincisi için daha da uzaklaşılmaz.
        XCTAssertEqual(ana.cevre(a, [l[0]], igne: true, hap: hap), c)
    }

    func testEczaneYoksaMahalleGorunur() { XCTAssertEqual(ana.cevre(a, [], igne: true, hap: hap).kamera.zoom, MAHALLE_ZOOM) }

    func testHapBasvuruIsaretiniOrtmez() {
        for igne in [true, false] {
            // İşaretin kapladığı yer, ucu ya da ortası 0,0'da; y aşağı doğru.
            let isaret = igne ? Oran(-15, -42, 15, 0) : Oran(-10, -10, 10, 10)
            for aci in stride(from: 0.0, to: 360.0, by: 5.0) {
                for uzak in [0.0, 3.0, 12.0, 30.0] {
                    let dx = uzak * cos(radyan(aci))
                    let dy = uzak * sin(radyan(aci))
                    for yon in yonler(dx, dy, igne: igne) {
                        XCTAssertFalse(hap.govde(yon).kaydir(dx, dy).kesisir(isaret), "\(igne) \(aci) \(uzak) \(yon)")
                    }
                }
            }
        }
    }

    func testUcuncuEczaneDugmelerinAltindaKalmaz() {
        let genis = Pencere(411, 914, 8, 130, 403, 450)
        let engel = Oran(341, 320, 411, 446)
        let l = [yakin(0.5, 0.35), yakin(0.1, -0.9), yakin(-0.75, 0.8)]
        func cakisir(_ c: Cevre) -> Bool {
            let n = genis.nokta(c.kamera, l[2])
            return Pencere.KUCUK_HAP.kaydir(n.x, n.y).kesisir(engel)
        }
        XCTAssertTrue(cakisir(genis.cevre(a, l, igne: false, hap: hap)))
        let c = genis.cevre(a, l, igne: false, hap: hap, engel: engel)
        XCTAssertFalse(cakisir(c))
        XCTAssertGreaterThanOrEqual(c.kamera.zoom, MAHALLE_ZOOM - 0.7)
    }

    func testEnYakinDaDugmelerinAltindaKalmaz() {
        let engel = Oran(300, 180, 411, 250)
        let l = [yakin(-0.2, 0.5)]
        let c = ana.cevre(a, l, igne: true, hap: hap, engel: engel)
        denetle(c, l[0])
        let n = ana.nokta(c.kamera, l[0])
        XCTAssertFalse(hap.yer(c.yon).kaydir(n.x, n.y).kesisir(engel))
    }

    // --- Etiket yerleşimi ---

    private func noktalar(_ l: [Konum]) -> [DuzenNoktasi] { l.enumerated().map { DuzenNoktasi(no: $0.offset, konum: $0.element, yazi: "1,\($0.offset)") } }

    func testCakisanEtiketinYakinOlaniKalir() {
        let k = Kamera(merkez: a, zoom: 14)
        let l = noktalar([yakin(0, 0), yakin(0.01, 0.01), yakin(1, 0)])
        XCTAssertEqual(haritaDuzeni(l, kamera: k, en: 400, boy: 400, dolu: []), [.hap(no: 0, yazi: "1,0"), .nokta(no: 1), .hap(no: 2, yazi: "1,2")])
        // Öndeki hapın altına etiket konmaz ama nokta yine durur.
        XCTAssertEqual(haritaDuzeni([l[0]], kamera: k, en: 400, boy: 400, dolu: [Oran(180, 180, 220, 220)]), [.nokta(no: 0)])
    }

    func testUzaktanKumelenirVeEczaneKaybolmaz() {
        let l = noktalar([yakin(0, 0), yakin(0.5, 0), yakin(0, 0.5), yakin(0.5, 0.5), yakin(90, 0)])
        let uzaktan = haritaDuzeni(l, kamera: Kamera(merkez: a, zoom: 8), en: 400, boy: 400, dolu: [])
        XCTAssertEqual(uzaktan.count, 2)
        if case .kume(_, let adet, let kutu)? = uzaktan.first {
            XCTAssertEqual(adet, 4)
            XCTAssertTrue(l.prefix(4).allSatisfy { kutu.icerir($0.konum) })
        } else { XCTFail("küme yok") }
        XCTAssertEqual(uzaktan.last, .hap(no: 4, yazi: "1,4"))
        let yakindan = haritaDuzeni(l, kamera: Kamera(merkez: a, zoom: 10), en: 400, boy: 400, dolu: [])
        XCTAssertEqual(yakindan.count, 5, "bu yakınlıkta küme yoktur")
    }
}
