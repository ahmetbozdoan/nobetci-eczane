import Foundation

let VERI_ADRESI = "https://pofitostudio.com/api/nobet/v1/tum.json"

struct HazirListe: Equatable {
    var liste: Liste
    /// Sunucunun listeyi en son verdiği ya da "değişmedi" dediği an.
    var indirildi: Date
    /// `indirildi`, son çağrıda oldu.
    var taze: Bool
}

enum ListeDurumu: Equatable {
    case yukleniyor
    case hazir(HazirListe)
    case yok

    var hazirListe: HazirListe? {
        if case .hazir(let h) = self { return h }
        return nil
    }
}

enum Yanit: Equatable {
    /// `tarih`: sunucunun verdiği Last-Modified, yazıldığı gibi.
    case yeni(govde: Data, tarih: String?)
    case degismedi
    case hata
}

/// Listeyi indirir ve telefonda saklar. İki işlev de diske ya da ağa dokunur, arka iş parçacığında çağrılır.
final class ListeDeposu {
    typealias Indir = (_ tarih: String?) throws -> Yanit

    private let klasor: URL
    private let indir: Indir
    private let dosya: URL
    private let tarihDosyasi: URL
    private let anDosyasi: URL

    // İndirme sırasında yerel() beklemesin diye yenilemenin kilidi ayrıdır.
    private let yenilemeKilidi = NSLock()
    private let kilit = NSLock()

    /// Aynı listeyi her çağrıda yeniden çözmemek için.
    private var bellek: HazirListe?

    init(klasor: URL, indir: @escaping Indir) {
        self.klasor = klasor
        self.indir = indir
        dosya = klasor.appendingPathComponent("liste.json")
        tarihDosyasi = klasor.appendingPathComponent("liste.tarih")
        anDosyasi = klasor.appendingPathComponent("liste.an")
    }

    /// Ağa çıkmadan, son saklanan liste.
    func yerel() -> ListeDurumu {
        kilit.lock()
        defer { kilit.unlock() }
        if bellek == nil, let veri = try? Data(contentsOf: dosya), let liste = try? Liste.oku(veri) {
            // Anı okunamayan liste eski sayılır ve hemen yenilenir.
            let an = oku(anDosyasi).flatMap { Double($0) } ?? 0
            bellek = HazirListe(liste: liste, indirildi: Date(timeIntervalSince1970: an), taze: false)
        }
        guard var h = bellek else { return .yok }
        h.taze = false
        return .hazir(h)
    }

    /// Sunucuya sorar. Ağ yoksa ya da yanıt bozuksa saklanan listeyi `taze = false` ile verir.
    func yenile() -> ListeDurumu {
        yenilemeKilidi.lock()
        defer { yenilemeKilidi.unlock() }
        let eski = yerel()
        // Okunamayan listenin tarihi gönderilirse sunucu "değişmedi" der ve liste hiç gelmez.
        let tarih = eski.hazirListe == nil ? nil : oku(tarihDosyasi)
        let simdi = Date()
        // Ağ hatası ya da bozuk yanıt: eldeki liste geçerli kalır.
        guard let yanit = try? indir(tarih) else { return eski }
        switch yanit {
        case .yeni(let govde, let yeniTarih):
            guard let liste = try? Liste.oku(govde) else { return eski }
            let h = HazirListe(liste: liste, indirildi: simdi, taze: true)
            kilit.lock()
            defer { kilit.unlock() }
            bellek = h
            sakla(govde, yeniTarih, simdi)
            return .hazir(h)
        case .degismedi:
            guard var h = eski.hazirListe else { return eski }
            h.indirildi = simdi
            h.taze = true
            kilit.lock()
            defer { kilit.unlock() }
            bellek = h
            try? yaz(anDosyasi, Data(String(simdi.timeIntervalSince1970).utf8))
            return .hazir(h)
        case .hata:
            return eski
        }
    }

    /// Yer yoksa liste bu açılışta bellekten gösterilir.
    private func sakla(_ govde: Data, _ tarih: String?, _ an: Date) {
        do {
            try klasoruAc()
            // Önce eski tarih ve an silinir: arada kapanırsa yenileri eski listeyle kalmaz, en çok bir kez fazladan iner.
            try? FileManager.default.removeItem(at: tarihDosyasi)
            try? FileManager.default.removeItem(at: anDosyasi)
            try yaz(dosya, govde)
            try yaz(anDosyasi, Data(String(an.timeIntervalSince1970).utf8))
            if let t = tarih { try yaz(tarihDosyasi, Data(t.utf8)) }
        } catch {}
    }

    /// Liste her gün yeniden iner, yedeğe girmesi gerekmez.
    private func klasoruAc() throws {
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        var u = klasor
        var d = URLResourceValues()
        d.isExcludedFromBackup = true
        try? u.setResourceValues(d)
    }

    /// Yarım dosya kalmaz: `.atomic` önce geçici ada yazar, sonra adını değiştirir.
    private func yaz(_ hedef: URL, _ veri: Data) throws { try veri.write(to: hedef, options: .atomic) }

    private func oku(_ f: URL) -> String? {
        guard let s = try? String(contentsOf: f, encoding: .utf8), !s.isEmpty else { return nil }
        return s
    }

    /// Uygulamanın kendi klasörü.
    static func klasorum() -> URL {
        let kok = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return kok.appendingPathComponent("liste", isDirectory: true)
    }
}

/// Yönlendirme izlenirse anahtar başka bir sunucuya gidebilir; bu yüzden izlenmez.
private final class YonlendirmeYok: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Ağ iş parçacığının bekleyene bıraktığı yanıt.
private final class GelenYanit { var yanit = Yanit.hata }

/// Gerçek indirici. İsteğe konum ya da aranan yer eklenmez. Yanıt gelene kadar çağıran iş parçacığını bekletir.
/// `siniflar`: yalnız testte sahte sunucu için.
func agdanIndir(_ adres: String = VERI_ADRESI, anahtar: String = NOBET_ANAHTAR, siniflar: [AnyClass]? = nil) -> ListeDeposu.Indir {
    let ayar = URLSessionConfiguration.ephemeral
    ayar.timeoutIntervalForRequest = 10
    ayar.timeoutIntervalForResource = 40
    ayar.requestCachePolicy = .reloadIgnoringLocalCacheData
    ayar.urlCache = nil
    ayar.httpCookieStorage = nil
    ayar.httpShouldSetCookies = false
    if let s = siniflar { ayar.protocolClasses = s }
    let oturum = URLSession(configuration: ayar, delegate: YonlendirmeYok(), delegateQueue: nil)

    return { tarih in
        // Anahtarsız derleme sunucuyu boşuna yormaz.
        guard !anahtar.isEmpty, let u = URL(string: adres) else { return .hata }
        var istek = URLRequest(url: u)
        istek.setValue(anahtar, forHTTPHeaderField: "X-Nobet-Anahtar")
        // Sunucu ETag vermiyor, değişmeyen listeyi yalnız tarihle bilir.
        if let t = tarih { istek.setValue(t, forHTTPHeaderField: "If-Modified-Since") }

        let bitti = DispatchSemaphore(value: 0)
        let gelen = GelenYanit()
        oturum.dataTask(with: istek) { veri, yanit, _ in
            if let y = yanit as? HTTPURLResponse {
                if y.statusCode == 200, let v = veri {
                    gelen.yanit = .yeni(govde: v, tarih: y.value(forHTTPHeaderField: "Last-Modified"))
                } else if y.statusCode == 304 {
                    gelen.yanit = .degismedi
                }
                // Anahtar kabul edilmezse 403 gelir: eldeki liste kalır, yoksa "liste alınamadı" denir.
            }
            bitti.signal()
        }.resume()
        bitti.wait()
        return gelen.yanit
    }
}
