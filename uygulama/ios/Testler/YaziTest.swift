import XCTest
@testable import NobetciEczane

final class YaziTest: XCTestCase {
    private func acik(_ saat: String) -> String {
        Yazi.acik(eczane(baslangic: "2026-12-29T07:00:00+03:00", bitis: "2026-12-30T\(saat):00+03:00"), an("2026-12-30T00:00:00+03:00"))
    }
    private func basliyor(_ saat: String) -> String { Yazi.basliyor(eczane(baslangic: "2026-12-29T\(saat):00+03:00"), an("2026-12-29T00:00:00+03:00")) }

    func testKm() {
        let l: [(Double, String)] = [(0.68, "0,7"), (0.04, "0,1"), (0, "0,1"), (12.44, "12"), (5, "5,0"), (9.94, "9,9"), (9.96, "10"), (10, "10"), (12.5, "13"), (1234, "1234")]
        for (d, y) in l { XCTAssertEqual(Yazi.km(d), y) }
    }

    func testAcikButunSaatVeYarimlar() {
        let tam = ["", "e", "ye", "e", "e", "e", "ya", "ye", "e", "a", "a", "e", "ye", "e", "e", "e", "ya", "ye", "e", "a", "ye", "e", "ye", "e"]
        for s in 0..<24 {
            let ss = s < 10 ? "0\(s)" : "\(s)"
            if s > 0 { XCTAssertEqual(acik("\(ss):00"), "Nöbetçi, \(ss):00'\(tam[s]) kadar") }
            XCTAssertEqual(acik("\(ss):30"), "Nöbetçi, \(ss):30'a kadar")
        }
    }

    func testAcikGeceYarisiVeAradakiDakikalar() {
        XCTAssertEqual(acik("23:59"), "Nöbetçi, gece yarısına kadar")
        XCTAssertEqual(acik("00:00"), "Nöbetçi, gece yarısına kadar")
        XCTAssertEqual(acik("07:59"), "Nöbetçi, 07:59'a kadar")
        XCTAssertEqual(acik("08:45"), "Nöbetçi, 08:45'e kadar")
        XCTAssertEqual(acik("08:20"), "Nöbetçi, 08:20'ye kadar")
        XCTAssertEqual(acik("08:06"), "Nöbetçi, 08:06'ya kadar")
    }

    func testBasliyor() {
        let l: [(String, String)] = [
            ("19:00", "da"),
            ("18:00", "de"),
            ("18:30", "da"),
            ("17:30", "da"),
            ("20:00", "de"),
            ("08:00", "de"),
            ("13:00", "te"),
            ("16:00", "da"),
            ("17:31", "de"),
            ("08:08", "de"),
            ("08:40", "ta"),
            ("00:00", "da"),
        ]
        for (s, y) in l { XCTAssertEqual(basliyor(s), "Nöbet \(s)'\(y) başlıyor") }
    }

    func testErtesiGunBitenNobet() {
        func yaz(_ bitis: String, _ simdi: String) -> String { Yazi.acik(eczane(baslangic: "2026-12-29T08:00:00+03:00", bitis: bitis), an(simdi)) }
        XCTAssertEqual(yaz("2026-12-30T19:00:00+03:00", "2026-12-29T20:00:00+03:00"), "Nöbetçi, yarın 19:00'a kadar")
        XCTAssertEqual(yaz("2026-12-30T12:00:00+03:00", "2026-12-29T20:00:00+03:00"), "Nöbetçi, yarın 12:00'ye kadar")
        XCTAssertEqual(yaz("2026-12-30T11:59:00+03:00", "2026-12-29T20:00:00+03:00"), "Nöbetçi, 11:59'a kadar")
        XCTAssertEqual(yaz("2026-12-30T19:00:00+03:00", "2026-12-30T00:00:00+03:00"), "Nöbetçi, 19:00'a kadar")
        XCTAssertEqual(yaz("2026-12-30T08:30:00+03:00", "2026-12-29T23:59:00+03:00"), "Nöbetçi, 08:30'a kadar")
    }

    func testErtesiGeceYarisi() {
        func yaz(_ bitis: String, _ simdi: String = "2026-12-29T20:00:00+03:00") -> String { Yazi.acik(eczane(bitis: bitis), an(simdi)) }
        XCTAssertEqual(yaz("2026-12-29T23:59:00+03:00"), "Nöbetçi, gece yarısına kadar")
        XCTAssertEqual(yaz("2026-12-30T00:00:00+03:00"), "Nöbetçi, gece yarısına kadar")
        XCTAssertEqual(yaz("2026-12-30T23:59:00+03:00"), "Nöbetçi, yarın gece yarısına kadar")
        XCTAssertEqual(yaz("2026-12-31T00:00:00+03:00"), "Nöbetçi, yarın gece yarısına kadar")
        // Yıl dönerken de aynı.
        XCTAssertEqual(yaz("2027-01-01T00:00:00+03:00", "2026-12-31T20:00:00+03:00"), "Nöbetçi, gece yarısına kadar")
        XCTAssertEqual(yaz("2027-01-01T19:00:00+03:00", "2026-12-31T20:00:00+03:00"), "Nöbetçi, yarın 19:00'a kadar")
    }

    func testBasliyorGunuSoyler() {
        func yaz(_ baslangic: String) -> String { Yazi.basliyor(eczane(baslangic: baslangic), an("2026-12-29T17:00:00+03:00")) }
        XCTAssertEqual(yaz("2026-12-29T18:00:00+03:00"), "Nöbet 18:00'de başlıyor")
        XCTAssertEqual(yaz("2026-12-30T09:00:00+03:00"), "Nöbet yarın 09:00'da başlıyor")
        XCTAssertEqual(yaz("2026-12-30T00:00:00+03:00"), "Nöbet gece yarısı başlıyor")
        XCTAssertEqual(yaz("2026-12-31T09:00:00+03:00"), "Nöbet 31 Aralık 09:00'da başlıyor")
    }

    func testKibrisKendiSaatiyleYazilir() {
        // Kışın Gazimağusa, İstanbul'dan bir saat geridedir.
        var e = eczane(baslangic: "2026-12-29T19:00:00+02:00", bitis: "2026-12-30T08:00:00+02:00", il: "kktc")
        XCTAssertEqual(Yazi.acik(e, an("2026-12-29T20:00:00+02:00")), "Nöbetçi, 08:00'e kadar")
        XCTAssertEqual(Yazi.basliyor(e, an("2026-12-29T10:00:00+02:00")), "Nöbet 19:00'da başlıyor")
        e.il = "mersin"
        XCTAssertEqual(Yazi.acik(e, an("2026-12-29T20:00:00+02:00")), "Nöbetçi, 09:00'a kadar")
    }

    func testGuncellendi() {
        func yaz(_ simdi: String) -> String { Yazi.guncellendi(an("2026-12-29T17:31:04+03:00"), an(simdi)) }
        XCTAssertEqual(yaz("2026-12-29T22:00:00+03:00"), "Liste bugün 17:31'de güncellendi.")
        XCTAssertEqual(yaz("2026-12-30T01:00:00+03:00"), "Liste dün 17:31'de güncellendi.")
        XCTAssertEqual(yaz("2026-12-31T01:00:00+03:00"), "Liste 29 Aralık 17:31'de güncellendi.")
    }

    func testSaatDilimindenBagimsiz() {
        let eski = NSTimeZone.default
        defer { NSTimeZone.default = eski }
        for b in ["America/New_York", "Asia/Tokyo"] {
            if let t = TimeZone(identifier: b) { NSTimeZone.default = t }
            XCTAssertEqual(acik("08:30"), "Nöbetçi, 08:30'a kadar")
        }
    }

    func testTelefon() {
        XCTAssertEqual(Yazi.telefon("+903120001753"), "0312 000 17 53")
        XCTAssertEqual(Yazi.telefon("+35722123456"), "+35722123456")
        XCTAssertEqual(Yazi.telefon("112"), "112")
    }

    func testSade() {
        let l: [(String, String)] = [
            ("Ümitköy", "umitkoy"),
            ("IĞDIR", "igdir"),
            ("İstanbul", "istanbul"),
            ("Elâzığ", "elazig"),
            ("Hakkâri", "hakkari"),
            ("ŞÇÖÜ", "scou"),
            ("  14.Mayıs-Evler ", "14 mayis evler"),
            ("i\u{0307}pek", "ipek"),
            ("S\u{0327}ifa", "sifa"),
            ("", ""),
            ("İSTANBUL", "istanbul"),
        ]
        for (g, c) in l { XCTAssertEqual(Yazi.sade(g), c) }
    }

    func testKisaAd() {
        for (g, c) in [("Ezgi Eczanesi", "Ezgi"), ("EZGİ ECZANESİ", "EZGİ"), ("Eczane Eczanesi", "Eczane"), ("Eczanesi", "Eczanesi"), ("Merkez", "Merkez")] {
            XCTAssertEqual(Yazi.kisaAd(eczane(g)), c)
        }
    }

    func testMahalleSokak() {
        let l: [(String, String)] = [
            ("Sağlık Mah.Tuna Cad.Sağlık 1 Sokak No:37/A", "Sağlık Mah. Tuna Cad. Sağlık 1 Sokak"),
            ("Kuyu Köyü No:77/C", "Kuyu Köyü"),
            ("Cumhuriyet Cad. Kurt Sok. No:2/A", "Cumhuriyet Cad. Kurt Sok."),
            ("Bahçelievler Mh.Mert Sk.No:15", "Bahçelievler Mah. Mert Sk."),
            ("Aydinlikevler Mh. Sokullu Cd.N0:26/B", "Aydinlikevler Mah. Sokullu Cd."),
            ("Camikebir Mh.İnönü Bulvarıno:149", "Camikebir Mah. İnönü Bulvarı"),
            ("Refık Özsoy Bulvarıno 72", "Refık Özsoy Bulvarı"),
            ("Raman Mah. Edip Solmaz Bulvarı Mo:115/B", "Raman Mah. Edip Solmaz Bulvarı"),
            ("Barış Mah. 50030 Sok. 5/A", "Barış Mah. 50030 Sok."),
            ("Zile Cd.8", "Zile Cd."),
            ("Kınalıada Mahallesi İskele Sokak, 3/B", "Kınalıada Mah. İskele Sokak"),
            ("Altunizade Mahallesi,Mahir İz Caddesi No:16", "Altunizade Mah. Mahir İz Caddesi"),
            ("Nalbantoglu Mah. 2.Düzce Bulvarı 17/5B", "Nalbantoglu Mah. 2. Düzce Bulvarı"),
            ("Küçük Çiğli Mh. 8780/33 No:15", "Küçük Çiğli Mah. 8780/33"),
            ("Bartın İli Ulus İlçesi Abdipaşa Beldesi Yeşilpazar Mah.73/C", "Yeşilpazar Mah."),
            ("Diyarbakır İli Eğil İlçesi Yenısehır Mah. Saglık Ocagı Sok. No:33", "Yenısehır Mah. Saglık Ocagı Sok."),
            ("Hürrıyet Cad. No:129 Atatürk Mah", "Atatürk Mah. Hürrıyet Cad."),
            ("649/7 Sk. No:30 Göksu Mah", "Göksu Mah. 649/7 Sk."),
            ("*(GECE SAAT 02:00'A KADAR AÇIK)* GÖYNÜK MAH.AHU ÜNAL AYSAL CAD.NO:30/P-R KEMER ANTALYA (SGK ANLAŞMASI YOKTUR.)", "Göynük Mah. Ahu Ünal Aysal Cad."),
            ("Yeni Mahalle Mah. Zafer Cad. No:38", "Yeni Mahalle Mah. Zafer Cad."),
            ("Yenimahalle Dökümcüler Cad. No:55/A", "Yenimahalle Dökümcüler Cad."),
            ("Defne Devlet Hastanesi Karşısı", "Defne Devlet Hastanesi Karşısı"),
            ("Topçular Mah.Gazanfer Bilge Bul.Tuana 3 Sitesi F Blok No:172F/60", "Topçular Mah. Gazanfer Bilge Bul."),
            ("Eski Odun Pazarı 4 Nolu Sağlık Ocağı Arkası Tahsin Ünal Mh. Faik Kayserilioğlu Cad. No:68", "Tahsin Ünal Mah. Faik Kayserilioğlu Cad."),
            ("MANOLYA SOKAK NO:19", "Manolya Sokak"),
            ("Selçuklu Mah. Şehit Mesut Ardınç Caddesi Ne:14/B", "Selçuklu Mah. Şehit Mesut Ardınç Caddesi"),
            ("OSMANGAZİ MH. 597 SK. NO:36/A", "Osmangazi Mah. 597 Sk."),
        ]
        for (g, c) in l { XCTAssertEqual(Yazi.mahalleSokak(eczane(adres: g)), c, g) }
    }

    func testMahalleSokakBosKalmaz() {
        for a in ["No:5", "12/A", "Mah.", "(Merkez)", "-", "No:3 Çarşı"] {
            XCTAssertFalse(Yazi.mahalleSokak(eczane(adres: a)).trimmingCharacters(in: .whitespaces).isEmpty, a)
        }
        XCTAssertEqual(Yazi.mahalleSokak(eczane(adres: "")), "")
    }

    func testMahalle() {
        let l: [(String, String?)] = [
            ("Sağlık Mah.Tuna Cad.Sağlık 1 Sokak No:37/A", "Sağlık Mah."),
            ("Bahçeşehir 1. Kısım Mah. Vali Recep Yazıcıoğlu Cad. B Blok No:50C Bahçeşehir 1. Kısım Mah.", "Bahçeşehir 1. Kısım Mah."),
            ("Mahmut Şevket Paşa Mahallesi Mithat Paşa Caddesi, 31B", "Mahmut Şevket Paşa Mah."),
            ("Dr. Salih Miroğlu Caddesi, Değirmentaşı Mahallesi Orkoz Apt. No: 2, Girne", "Değirmentaşı Mah."),
            ("Serinyol Beld.Hatay Cad.Akincilar Mah.Haydar Yolcu Apt.339/1", "Akincilar Mah."),
            ("Park Hastanesi Karşısı Alibeyli Mah.Karaoğlanoğlu Sk.", "Alibeyli Mah."),
            ("Fatikli Mah", "Fatikli Mah."),
            ("Yenimahalle Dökümcüler Cad. No:55/A", "Yenimahalle"),
            ("Kuyu Köyü No:77/C", "Kuyu Köyü"),
            ("Cumhuriyet Cad. Kurt Sok. No:2/A", nil),
            ("Mahmudiye Cad. No:3", nil),
            ("Mah. Tuna Cad.", nil),
            ("Uğur Mumcu Cad. Karakum Girne", nil),
            ("", nil),
        ]
        for (g, c) in l { XCTAssertEqual(Yazi.mahalle(eczane(adres: g)), c, g) }
    }

    func testAdresinAralariAcilir() {
        let l: [(String, String)] = [
            ("Sağlık Mah.Tuna Cad.Sağlık 1 Sokak No:37/A", "Sağlık Mah. Tuna Cad. Sağlık 1 Sokak No:37/A"),
            ("Mutlukent Mah. 2432.Cad. No:5", "Mutlukent Mah. 2432. Cad. No:5"),
            ("Mutlukent Mah. 2432. Cad. No:37/A", "Mutlukent Mah. 2432. Cad. No:37/A"),
            ("T.C. Sağlık Bakanlığı yanı", "T.C. Sağlık Bakanlığı yanı"),
            ("S.S.K. Hastanesi karşısı,Merkez", "S.S.K. Hastanesi karşısı, Merkez"),
            ("M.Kemal Mah.1. Sok.No:3", "M. Kemal Mah. 1. Sok. No:3"),
            ("Yol 1.5 km, 12,5 ada", "Yol 1.5 km, 12,5 ada"),
            ("  Atatürk   Cad. , No:1 ", "Atatürk Cad., No:1"),
            ("", ""),
        ]
        for (a, y) in l { XCTAssertEqual(Yazi.adres(a), y) }
    }
}
