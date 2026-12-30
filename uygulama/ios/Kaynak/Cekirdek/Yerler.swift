import Foundation

enum YerTuru: String { case il = "IL", ilce = "ILCE", mahalle = "MAHALLE" }

struct Kutu: Hashable {
    let guney: Double
    let bati: Double
    let kuzey: Double
    let dogu: Double

    var orta: Konum { Konum(enlem: (guney + kuzey) / 2, boylam: (bati + dogu) / 2) }

    func icerir(_ k: Konum) -> Bool { k.enlem >= guney && k.enlem <= kuzey && k.boylam >= bati && k.boylam <= dogu }

    /// Kutunun `k`'ya en yakın noktası; `k` içerideyse kendisi.
    func enYakinNokta(_ k: Konum) -> Konum {
        Konum(enlem: min(kuzey, max(guney, k.enlem)), boylam: min(dogu, max(bati, k.boylam)))
    }
}

/// `ilce` yalnız mahallede doludur. İlçenin adı `ad` alanındadır.
struct Yer: Hashable {
    var tur: YerTuru
    var ad: String
    var ilce: String?
    var il: String
    var merkez: Konum
    var kutu: Kutu

    /// Eczane bu ilde ya da ilçede mi? Mahalle için hep false, çünkü kaynak mahalleyi ayrı vermez.
    /// İl merkezine eczane listesi "Merkez", yer listesi "Bolu Merkez" der; ikisi burada eşlenir.
    func icerir(_ e: Eczane) -> Bool {
        if tur == .mahalle || Yazi.sade(il) != e.il { return false }
        if tur == .il { return true }
        let benim = Yazi.sade(ad)
        let onun = Yazi.sade(e.ilce)
        return benim == onun || (onun == "merkez" && benim == "\(e.il) merkez")
    }
}

/// İl, ilçe ve mahalle listesi (© OpenStreetMap, ODbL). Yüklendikten sonra değişmez, her iş parçacığından okunabilir.
final class Yerler {
    enum OkumaHatasi: Error { case bozuk }

    /// Bir ilçe ve mahalleleri. Arama anahtarları hız için UTF-8 bayt dizisidir.
    private struct Ilce {
        let yer: Yer
        let anahtar: [UInt8]
        let ilAnahtari: [UInt8]
        let adlar: [String]
        let anahtarlar: [[UInt8]]
        let konumlar: [Konum]

        func mahalle(_ i: Int) -> Yer {
            let k = konumlar[i]
            // Kaynakta mahalle sınırı yok, yaklaşık 1,5 km'lik bir çevre verilir.
            return Yer(tur: .mahalle, ad: adlar[i], ilce: yer.ad, il: yer.il, merkez: k,
                       kutu: Kutu(guney: k.enlem - 0.007, bati: k.boylam - 0.009, kuzey: k.enlem + 0.007, dogu: k.boylam + 0.009))
        }
    }

    private let gruplar: [Ilce]
    private let ilListesi: [Yer]
    private let ilAnahtarlari: [[UInt8]]

    /// Aynı adlı uzak ilçenin önüne geçebilen mahallenin en çok uzaklığı, km.
    private static let YANI_BASI = 15.0
    private static let EKLER: Set<String> = ["mah", "mh", "koyu", "ilcesi", "ili"]

    /// Satır biçimi (arac/yerler.mjs üretir), sekmeyle ayrılır: il, ilçe, "enlem0,boylam0,enlem1,boylam1",
    /// "ad|ad|...", "enlem farkı,boylam farkı,...". Dereceler 1000 ile çarpılıdır, farklar kutunun ilk köşesine göredir.
    init(_ metin: String) throws {
        var l: [Ilce] = []
        for s in metin.split(whereSeparator: { $0.isNewline }) { l.append(try Yerler.satir(s)) }
        gruplar = l

        var sira: [String] = []
        var ilceleri: [String: [Ilce]] = [:]
        for g in l {
            if ilceleri[g.yer.il] == nil { sira.append(g.yer.il) }
            ilceleri[g.yer.il, default: []].append(g)
        }
        ilListesi = sira.map { il -> Yer in
            let hepsi = ilceleri[il] ?? []
            let kutular = hepsi.map { $0.yer.kutu }
            let kutu = Kutu(guney: kutular.map { $0.guney }.min() ?? 0, bati: kutular.map { $0.bati }.min() ?? 0,
                            kuzey: kutular.map { $0.kuzey }.max() ?? 0, dogu: kutular.map { $0.dogu }.max() ?? 0)
            let merkezli = hepsi.first { $0.anahtar == $0.ilAnahtari + Array(" merkez".utf8) || $0.anahtar == $0.ilAnahtari }
            return Yer(tur: .il, ad: il, ilce: nil, il: il, merkez: merkezli?.yer.merkez ?? kutu.orta, kutu: kutu)
        }
        ilAnahtarlari = ilListesi.map { Array(Yazi.sade($0.ad).utf8) }
    }

    /// Uygulamanın içindeki liste.
    static func paketten() throws -> Yerler {
        guard let u = Bundle.main.url(forResource: "yerler", withExtension: "txt") else { throw OkumaHatasi.bozuk }
        return try Yerler(String(contentsOf: u, encoding: .utf8))
    }

    private static func satir(_ s: Substring) throws -> Ilce {
        let p = s.split(separator: "\t", omittingEmptySubsequences: false)
        guard p.count == 5 else { throw OkumaHatasi.bozuk }
        let kose = p[2].split(separator: ",").compactMap { Int($0) }
        let tumAdlar = p[3].split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
        let fark = p[4].split(separator: ",").compactMap { Int($0) }
        guard kose.count == 4, fark.count == tumAdlar.count * 2 else { throw OkumaHatasi.bozuk }

        var adlar: [String] = []
        var anahtarlar: [[UInt8]] = []
        var konumlar: [Konum] = []
        for (i, ad) in tumAdlar.enumerated() {
            let a = Yazi.sade(ad)
            // Haritada adı yalnız "mahalle" yazılmış noktalar var, seçilecek bir şey anlatmazlar.
            if a.isEmpty || a == "mahalle" { continue }
            adlar.append(ad)
            anahtarlar.append(Array(a.utf8))
            konumlar.append(Konum(enlem: Double(kose[0] + fark[i * 2]) / 1000, boylam: Double(kose[1] + fark[i * 2 + 1]) / 1000))
        }
        let kutu = Kutu(guney: Double(kose[0]) / 1000, bati: Double(kose[1]) / 1000, kuzey: Double(kose[2]) / 1000, dogu: Double(kose[3]) / 1000)
        // İlçenin merkezi, içindeki aynı adlı yerdir (ilçe kasabası). Yoksa kutunun ortası.
        let ilce = String(p[1])
        let anahtar = Yazi.sade(ilce)
        let kasaba = Array((anahtar.hasSuffix(" merkez") ? String(anahtar.dropLast(7)) : anahtar).utf8)
        let sira = anahtarlar.firstIndex(of: kasaba)
        let merkez = sira.map { konumlar[$0] } ?? kutu.orta
        let il = String(p[0])
        return Ilce(yer: Yer(tur: .ilce, ad: ilce, ilce: nil, il: il, merkez: merkez, kutu: kutu),
                    anahtar: Array(anahtar.utf8), ilAnahtari: Array(Yazi.sade(il).utf8),
                    adlar: adlar, anahtarlar: anahtarlar, konumlar: konumlar)
    }

    func iller() -> [Yer] { ilListesi }

    func ilceler(_ il: String) -> [Yer] { gruplar.filter { $0.yer.il == il }.map { $0.yer } }

    func mahalleler(_ il: String, _ ilce: String) -> [Yer] {
        guard let g = gruplar.first(where: { $0.yer.il == il && $0.yer.ad == ilce }) else { return [] }
        return g.adlar.indices.map { g.mahalle($0) }
    }

    /// `k`'ya en yakın mahalle. 50 km içinde yer yoksa nil (yurt dışı, KKTC).
    func enYakin(_ k: Konum) -> Yer? {
        let oran = cos(radyan(k.enlem))
        var enAz = (50 / 111.2) * (50 / 111.2)
        var bulunan: (grup: Int, no: Int)?
        for (n, g) in gruplar.enumerated() {
            for i in g.konumlar.indices {
                let x = (g.konumlar[i].boylam - k.boylam) * oran
                let y = g.konumlar[i].enlem - k.enlem
                let u = x * x + y * y
                if u < enAz { enAz = u; bulunan = (n, i) }
            }
        }
        guard let b = bulunan else { return nil }
        return gruplar[b.grup].mahalle(b.no)
    }

    // --- Arama ---

    private struct Aday {
        let derece: Int
        let oncelik: Int
        let km: Double
        let sira: Int
        /// İl ise nil.
        let grup: Int?
        /// İlin ya da mahallenin sırası; ilçede -1.
        let no: Int

        func once(_ o: Aday) -> Bool {
            if derece != o.derece { return derece < o.derece }
            if oncelik != o.oncelik { return oncelik < o.oncelik }
            if km != o.km { return km < o.km }
            return sira < o.sira
        }
    }

    /// Her sözcük yerin adında, ilçesinde ya da ilinde geçmelidir; en az biri yerin kendi adında.
    /// Sıra: tam ad, baştan eşleşme, sözcük başı, içeren. Aynı derecede il ve ilçe mahalleden, yakın olan uzaktan önce gelir.
    /// Tek istisna: adı tam eşleşen ve `YANI_BASI` km içindeki mahalle, uzaktaki aynı adlı ilçenin gerisine düşmez.
    func ara(_ metin: String, _ yakin: Konum?, sinir: Int = 30) -> [Yer] {
        let sozcukler = Yerler.sozcukler(metin)
        if sozcukler.isEmpty || sinir <= 0 { return [] }

        /// Her zaman sıralı durur, en iyi önde.
        var enIyiler: [Aday] = []
        var sira = 0
        func ekle(_ derece: Int, _ tur: YerTuru, _ grup: Int?, _ no: Int, _ yer: Konum) {
            sira += 1
            let dolu = enIyiler.count == sinir
            if dolu, let son = enIyiler.last, derece > son.derece { return }
            let km = yakin.map { uzaklik($0, yer) } ?? 0
            let one = tur != .mahalle || (derece == 0 && yakin != nil && km <= Yerler.YANI_BASI)
            let a = Aday(derece: derece, oncelik: one ? 0 : 1, km: km, sira: sira, grup: grup, no: no)
            if dolu, let son = enIyiler.last, !a.once(son) { return }
            let n = enIyiler.firstIndex { a.once($0) } ?? enIyiler.count
            enIyiler.insert(a, at: n)
            if enIyiler.count > sinir { enIyiler.removeLast() }
        }
        // İl ve ilçe alandır: uzaklık ortasına değil, sınırına göre.
        func sinirda(_ y: Yer) -> Konum { yakin.map { y.kutu.enYakinNokta($0) } ?? y.merkez }

        for i in ilListesi.indices {
            let d = Yerler.derece(ilAnahtarlari[i], sozcukler, 0)
            if d >= 0 { ekle(d, .il, nil, i, sinirda(ilListesi[i])) }
        }
        for n in gruplar.indices {
            let g = gruplar[n]
            let ildeki = Yerler.eslesenler(g.ilAnahtari, sozcukler)
            let d = Yerler.derece(g.anahtar, sozcukler, ildeki)
            if d >= 0 { ekle(d, .ilce, n, -1, sinirda(g.yer)) }
            let ustte = ildeki | Yerler.eslesenler(g.anahtar, sozcukler)
            for i in g.anahtarlar.indices {
                let m = Yerler.derece(g.anahtarlar[i], sozcukler, ustte)
                if m >= 0 { ekle(m, .mahalle, n, i, g.konumlar[i]) }
            }
        }
        return enIyiler.map { a -> Yer in
            guard let g = a.grup else { return ilListesi[a.no] }
            return a.no < 0 ? gruplar[g].yer : gruplar[g].mahalle(a.no)
        }
    }

    /// "ümitköy mahallesi" gibi aramada yer adı olmayan ekler atılır; geriye bir şey kalmazsa bırakılır.
    private static func sozcukler(_ metin: String) -> [[UInt8]] {
        // Hangi sözcüğün eşleştiği bit maskesinde tutulur.
        let hepsi = Yazi.sade(metin).split(separator: " ").prefix(30).map { String($0) }
        var l: [[UInt8]] = []
        for (i, s) in hepsi.enumerated() where i == 0 || !(EKLER.contains(s) || s.hasPrefix("mahalle")) { l.append(Array(s.utf8)) }
        return l
    }

    /// `ad` içinde sözcük başında geçen arama sözcüklerinin maskesi.
    private static func eslesenler(_ ad: [UInt8], _ sozcukler: [[UInt8]]) -> Int {
        var maske = 0
        for i in sozcukler.indices where sozcukBasi(ad, sozcukler[i]) { maske |= 1 << i }
        return maske
    }

    /// 0 tam ad, 1 baştan, 2 sözcük başı, 3 içeren, -1 eşleşmez. `ustte`: ilçe ya da ilde zaten bulunan sözcükler.
    private static func derece(_ ad: [UInt8], _ sozcukler: [[UInt8]], _ ustte: Int) -> Int {
        var adda = 0
        for i in sozcukler.indices {
            if gecer(ad, sozcukler[i]) { adda |= 1 << i } else if ustte & (1 << i) == 0 { return -1 }
        }
        if adda == 0 { return -1 }
        var aranan: [UInt8] = []
        for i in sozcukler.indices where adda & (1 << i) != 0 {
            if !aranan.isEmpty { aranan.append(32) }
            aranan += sozcukler[i]
        }
        if ad == aranan { return 0 }
        if ad.starts(with: aranan) { return 1 }
        return sozcukBasi(ad, aranan) ? 2 : 3
    }

    private static func gecer(_ ad: [UInt8], _ s: [UInt8]) -> Bool {
        if s.count > ad.count { return false }
        for i in 0...(ad.count - s.count) where uyar(ad, s, i) { return true }
        return false
    }

    /// Adın başında ya da bir boşluktan sonra.
    private static func sozcukBasi(_ ad: [UInt8], _ s: [UInt8]) -> Bool {
        if s.count > ad.count { return false }
        for i in 0...(ad.count - s.count) where (i == 0 || ad[i - 1] == 32) && uyar(ad, s, i) { return true }
        return false
    }

    private static func uyar(_ ad: [UInt8], _ s: [UInt8], _ yer: Int) -> Bool {
        for j in s.indices where ad[yer + j] != s[j] { return false }
        return true
    }
}
