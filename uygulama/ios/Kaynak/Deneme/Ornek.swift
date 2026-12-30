#if DEBUG
import Foundation

/// Ekran görüntüsü için uydurma eczaneler ve sabit yer. Yalnız deneme derlemesindedir: `-ornek <durum>` ile açılır.
/// Buradaki adların, adreslerin ve telefonların hiçbiri gerçek değildir; ağdan liste istenmez.
@MainActor
enum Ornek {
    private static let kadikoy = Konum(enlem: 40.9903, boylam: 29.0290)

    static func model() -> Model? {
        guard let durum = UserDefaults.standard.string(forKey: "ornek") else { return nil }
        let kayit = UserDefaults(suiteName: "ornek") ?? .standard
        kayit.removePersistentDomain(forName: "ornek")
        let konum = KonumBulucu()
        konum.deneme = durum == "izinsiz" ? .some(nil) : .some(kadikoy)
        let govde = durum == "internetsiz" ? nil : json(durum)
        let klasor = FileManager.default.temporaryDirectory.appendingPathComponent("ornek-" + UUID().uuidString, isDirectory: true)
        let depo = ListeDeposu(klasor: klasor, indir: sabit(govde))
        let m = Model(depo: depo, tercihler: Tercihler(kayit), konumBulucu: konum, yolSoran: { istek, sonuc in
            let yollar = istek.hedefler.map { h -> Yol? in
                let km = uzaklik(istek.basvuru, h) * 1.35
                return Yol(km: km, saniye: km * 150)
            }
            DispatchQueue.main.async { sonuc(yollar, true) }
        }, internet: durum != "internetsiz")
        // Liste ve uzaklıklar yerleşince istenen ekran açılır.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { ac(durum, m) }
        return m
    }

    /// Arka iş parçacığında çağrılır.
    nonisolated private static func sabit(_ govde: Data?) -> ListeDeposu.Indir {
        return { _ in
            guard let g = govde else { return .hata }
            return .yeni(govde: g, tarih: nil)
        }
    }

    private static func ac(_ durum: String, _ m: Model) {
        switch durum {
        case "harita", "bos": m.buyut()
        case "liste": m.buyut(nil, .liste)
        case "secili": if case .enYakin(_, let l, _) = m.icerik { m.buyut(l.first?.eczane) }
        case "arama": m.aramaAc(anaIcin: false, yazarak: false, metin: "umitkoy")
        case "iller": m.aramaAc(anaIcin: false, yazarak: false)
        case "hakkinda": m.hakkinda(true)
        default: break
        }
    }

    // --- Uydurma liste ---

    private static let eczaneler: [(ad: String, ilce: String, adres: String, enlem: Double, boylam: Double)] = [
        ("Mavi Nar Eczanesi", "Kadıköy", "Örnek Mah. Deneme Cad. No:12/A", 40.9958, 29.0365),
        ("Kırlangıç Eczanesi", "Kadıköy", "Yeşilyaprak Mah. Uydurma Sok. No:4", 40.9822, 29.0405),
        ("Ay Işığı Eczanesi", "Kadıköy", "Örnek Mah. Papatya Sok. No:27", 40.9790, 29.0520),
        ("Çınaraltı Eczanesi", "Üsküdar", "Deneme Mah. Lale Cad. No:8", 41.0145, 29.0310),
        ("Papatya Örnek Eczanesi", "Ataşehir", "Uydurma Mah. Nergis Cad. No:51", 40.9925, 29.0870),
        ("Turna Eczanesi", "Üsküdar", "Örnek Mah. Menekşe Sok. No:3/B", 41.0260, 29.0480),
        ("Zeytindalı Eczanesi", "Maltepe", "Deneme Mah. Sümbül Cad. No:19", 40.9480, 29.1180),
        ("Deniz Kabuğu Eczanesi", "Beşiktaş", "Uydurma Mah. Zambak Sok. No:6", 41.0480, 29.0130),
    ]
    private static let uzaktaki = [(ad: "Yakamoz Örnek Eczanesi", ilce: "Silivri", adres: "Örnek Mah. Deneme Cad. No:1", enlem: 41.0740, boylam: 28.2470)]

    private static func json(_ durum: String) -> Data? {
        let simdi = Date()
        let bicim = ISO8601DateFormatter()
        var t = Calendar(identifier: .gregorian)
        t.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
        // Nöbet en az bir saat sonraki ilk 08:30'da biter.
        let sabah = t.nextDate(after: simdi.addingTimeInterval(3600), matching: DateComponents(hour: 8, minute: 30), matchingPolicy: .nextTime) ?? simdi.addingTimeInterval(12 * 3600)
        var bas = simdi.addingTimeInterval(-3 * 3600)
        var son = sabah
        if durum == "bekleniyor" { bas = simdi.addingTimeInterval(-20 * 3600); son = simdi.addingTimeInterval(-3600) }
        if durum == "sonra" { bas = simdi.addingTimeInterval(2 * 3600); son = simdi.addingTimeInterval(14 * 3600) }
        let kayitlar = (durum == "bos" ? uzaktaki : eczaneler).enumerated().map { i, e -> [String: Any] in
            ["il": "istanbul", "ilce": e.ilce, "ad": e.ad, "adres": e.adres, "tel": "+90216000000\(i + 1)",
             "enlem": e.enlem, "boylam": e.boylam, "baslangic": bicim.string(from: bas), "bitis": bicim.string(from: son)]
        }
        let guncel = bicim.string(from: simdi.addingTimeInterval(-3 * 3600))
        return try? JSONSerialization.data(withJSONObject: [
            "olusturuldu": guncel,
            "iller": [["kod": "istanbul", "ad": "İstanbul", "durum": "var", "guncellendi": guncel]],
            "eczaneler": kayitlar,
        ] as [String: Any])
    }
}
#endif
