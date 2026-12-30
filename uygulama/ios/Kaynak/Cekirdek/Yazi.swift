import Foundation

/// Ekranda görünen yazılar. Hiçbiri telefonun diline ya da saat dilimine bağlı değildir.
enum Yazi {
    private static let istanbul = takvim("Europe/Istanbul")
    private static let kibris = takvim("Asia/Famagusta")
    private static let aylar = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]

    private static func takvim(_ bolge: String) -> Calendar {
        var t = Calendar(identifier: .gregorian)
        // Türkiye yıl boyu UTC+3'tür; bölge bulunamazsa da saat doğru kalır.
        t.timeZone = TimeZone(identifier: bolge) ?? TimeZone(secondsFromGMT: 3 * 3600) ?? t.timeZone
        return t
    }

    /// 10 km'nin altı bir basamaklı, üstü tam sayı. En az "0,1".
    static func km(_ d: Double) -> String {
        let onda = max(1, Int((d * 10).rounded()))
        return onda < 100 ? "\(onda / 10),\(onda % 10)" : "\(Int(d.rounded()))"
    }

    /// "3 dk", "1 sa 5 dk". Yukarı yuvarlanır, en az bir dakika.
    static func sure(_ saniye: Double) -> String { sure(saniye, "sa", "dk") }

    /// Ekran okuyucu için: "1 saat 5 dakika".
    static func sureOkunur(_ saniye: Double) -> String { sure(saniye, "saat", "dakika") }

    private static func sure(_ saniye: Double, _ sa: String, _ dk: String) -> String {
        let n = max(1, Int((saniye / 60).rounded(.up)))
        var parca: [String] = []
        if n >= 60 { parca.append("\(n / 60) \(sa)") }
        if n % 60 > 0 { parca.append("\(n % 60) \(dk)") }
        return parca.joined(separator: " ")
    }

    // --- Saatler ---

    private struct Saat {
        let saat: Int
        let dakika: Int
        var geceYarisi: Bool { saat == 0 && dakika == 0 }
        var yazi: String { ikiHane(saat) + ":" + ikiHane(dakika) }
        private func ikiHane(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
    }

    private static func bolge(_ e: Eczane) -> Calendar { e.il == "kktc" ? kibris : istanbul }

    private static func saat(_ an: Date, _ t: Calendar) -> Saat {
        let p = t.dateComponents([.hour, .minute], from: an)
        return Saat(saat: p.hour ?? 0, dakika: p.minute ?? 0)
    }

    /// Günün başı; `fark` gün sonrası.
    private static func gun(_ an: Date, _ t: Calendar, _ fark: Int = 0) -> Date {
        let bas = t.startOfDay(for: an)
        return fark == 0 ? bas : t.startOfDay(for: t.date(byAdding: .day, value: fark, to: bas) ?? bas)
    }

    private static func gunAdi(_ g: Date, _ t: Calendar) -> String {
        let p = t.dateComponents([.day, .month], from: g)
        return "\(p.day ?? 1) \(aylar[(p.month ?? 1) - 1])"
    }

    /// "Nöbetçi, 08:30'a kadar". Ertesi gün öğleden sonra bitiyorsa "yarın" eklenir, yoksa bu akşam sanılır.
    static func acik(_ e: Eczane, _ simdi: Date) -> String {
        let b = bolge(e)
        let t = saat(e.bitis, b)
        // Kaynak gece yarısını 23:59 ya da 00:00 olarak yazar. 00:00 bir önceki günün sonudur.
        let geceYarisi = t.geceYarisi || (t.saat == 23 && t.dakika == 59)
        let biter = gun(e.bitis, b, t.geceYarisi ? -1 : 0)
        let yarin = biter > gun(simdi, b) && (geceYarisi || t.saat >= 12) ? "yarın " : ""
        let ne = geceYarisi ? "gece yarısına" : "\(t.yazi)'\(ek(t, yonelme, yonelmeOn))"
        return "Nöbetçi, \(yarin)\(ne) kadar"
    }

    /// "Nöbet 18:00'de başlıyor", ertesi gün için "Nöbet yarın 09:00'da başlıyor".
    static func basliyor(_ e: Eczane, _ simdi: Date) -> String {
        let b = bolge(e)
        let t = saat(e.baslangic, b)
        let g = gun(e.baslangic, b)
        let yarin = gun(simdi, b, 1)
        if t.geceYarisi && g == yarin { return "Nöbet gece yarısı başlıyor" }
        let ne: String
        if g == gun(simdi, b) { ne = "" } else if g == yarin { ne = "yarın " } else { ne = gunAdi(g, b) + " " }
        return "Nöbet \(ne)\(t.yazi)'\(ek(t, bulunma, bulunmaOn)) başlıyor"
    }

    /// "Liste bugün 17:31'de güncellendi."
    static func guncellendi(_ an: Date, _ simdi: Date) -> String {
        let t = saat(an, istanbul)
        let g = gun(an, istanbul)
        let ne: String
        if g == gun(simdi, istanbul) { ne = "bugün" } else if g == gun(simdi, istanbul, -1) { ne = "dün" } else { ne = gunAdi(g, istanbul) }
        return "Liste \(ne) \(t.yazi)'\(ek(t, bulunma, bulunmaOn)) güncellendi."
    }

    // Ek, saatin en son okunan sözcüğüne uyar: 08:30 "otuz"a, 18:00 "on sekiz"e.
    // Diziler rakama (sıfır, bir, ... dokuz) ve onluğa (sıfır, on, yirmi, otuz, kırk, elli) göredir.
    private static let yonelme = ["a", "e", "ye", "e", "e", "e", "ya", "ye", "e", "a"]
    private static let yonelmeOn = ["a", "a", "ye", "a", "a", "ye"]
    private static let bulunma = ["da", "de", "de", "te", "te", "te", "da", "de", "de", "da"]
    private static let bulunmaOn = ["da", "da", "de", "da", "ta", "de"]

    private static func ek(_ t: Saat, _ birler: [String], _ onlar: [String]) -> String {
        let n = t.dakika != 0 ? t.dakika : t.saat
        return n % 10 != 0 ? birler[n % 10] : onlar[n / 10]
    }

    // --- Ad, telefon, adres ---

    /// "+903120001753" -> "0312 000 17 53". Başka biçimdeki numara olduğu gibi kalır.
    static func telefon(_ t: String) -> String {
        guard t.hasPrefix("+90") else { return t }
        let n = Array(t.dropFirst(3))
        guard n.count == 10, n.allSatisfy({ rakam($0) }) else { return t }
        return "0" + String(n[0..<3]) + " " + String(n[3..<6]) + " " + String(n[6..<8]) + " " + String(n[8..<10])
    }

    /// Dar yerler için: "Ezgi Eczanesi" -> "Ezgi".
    static func kisaAd(_ e: Eczane) -> String {
        let ad = kirp(duzle(e.ad))
        return katla(ad).hasSuffix(" eczanesi") ? kirp(parca(ad, 0, boy(ad) - 9)) : ad
    }

    /// Adresin tamamı; "Mah.Tuna" gibi bitişik yazılmış yerleri ayrılır, "T.C.", "1.5", "No:37/A" olduğu gibi kalır.
    static func adres(_ a: String) -> String {
        kirp(noktalariAyir(degistir(boslukluNokta, degistir(bosluk, a, " "), "$1"), kisaltmaKalir: true))
    }

    /// "Sağlık Mah. Tuna Cad." Kapı numarası, tarif ve ilçe adı atılır. Adres doluysa sonuç boş olmaz.
    static func mahalleSokak(_ e: Eczane) -> String {
        let (mahalle, sokak) = adresiAyir(e.adres)
        let s = [mahalle ?? "", sokak].filter { !$0.isEmpty }.joined(separator: " ")
        if !s.isEmpty { return s }
        let duz = kirp(e.adres)
        return duz.isEmpty ? e.adres : duz
    }

    /// "Sağlık Mah." ya da köyse "Kuyu Köyü". Adreste yoksa nil.
    static func mahalle(_ e: Eczane) -> String? { adresiAyir(e.adres).mahalle }

    /// Arama anahtarı: küçük harf, Türkçe karaktersiz, noktalama yerine tek boşluk.
    static func sade(_ s: String) -> String {
        var b: [UInt16] = []
        b.reserveCapacity(s.utf16.count)
        for c in duzle(s).utf16 {
            if harfYaDaRakam(c) { b.append(katla(c)) } else if let son = b.last, son != 32 { b.append(32) }
        }
        if b.last == 32 { b.removeLast() }
        return String(decoding: b, as: UTF16.self)
    }

    // --- Harf katlama ---
    // Uzunluğu (UTF-16) korur: katlanmış metinde bulunan yer, asıl metinde de aynı yerdir.

    private static func katla(_ s: String) -> String { String(decoding: s.utf16.map { katla($0) }, as: UTF16.self) }

    private static let turkceler: [UInt16: UInt16] = {
        var t: [UInt16: UInt16] = [:]
        for (harfler, duz) in [("ıİîÎ", "i"), ("şŞ", "s"), ("ğĞ", "g"), ("üÜûÛ", "u"), ("öÖ", "o"), ("çÇ", "c"), ("âÂ", "a")] {
            for h in harfler.utf16 { t[h] = duz.utf16.first }
        }
        return t
    }()

    private static func katla(_ c: UInt16) -> UInt16 {
        if c < 0x80 { return c >= 65 && c <= 90 ? c + 32 : c }
        if let t = turkceler[c] { return t }
        // Çiftin yarısı olan birim tek başına harf değildir.
        guard let harf = Unicode.Scalar(c) else { return c }
        let ayrik = String(Character(harf)).decomposedStringWithCanonicalMapping.utf16.first ?? c
        guard let ilk = Unicode.Scalar(ayrik) else { return ayrik }
        return String(Character(ilk)).lowercased().utf16.first ?? ayrik
    }

    private static func harfYaDaRakam(_ c: UInt16) -> Bool {
        if c < 0x80 { return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
        guard let u = Unicode.Scalar(c) else { return false }
        return u.properties.isAlphabetic || u.properties.generalCategory == .decimalNumber
    }

    /// Ayrı yazılmış nokta ve çengelleri harfe katar ("i" + U+0307 gibi artıkları atar).
    private static func duzle(_ s: String) -> String {
        let artik: (UInt16) -> Bool = { $0 >= 0x0300 && $0 <= 0x036f }
        guard s.utf16.contains(where: artik) else { return s }
        return String(decoding: s.precomposedStringWithCanonicalMapping.utf16.filter { !artik($0) }, as: UTF16.self)
    }

    // --- Kalıplar ---
    // Çoğu katlanmış (küçük, Türkçe karaktersiz) metinde aranır.

    private static let YOL = "caddesi|cadde|cad|cd|sokagi|sokak|sok|sk|bulvari|bulvar|bulv|blv|bul|bylvari|meydani|cikmazi|yolu"
    // "No:5", "N0:6", "No 39", "No : 24", "Mo:115", "Ne:14". "1 No.lu" kapı numarası değildir.
    private static let KAPI = "(?:\\bn[o0]\\b(?! ?\\.? ?lu\\b)(?: ?[:.]|(?= ?\\d))|\\b[nm][oe] ?:)"
    private static let yolSonu = kalip("\\b(?:\(YOL))\\b\\.?")
    private static let kapi = kalip(KAPI)
    private static let mahalleSozu = kalip("\\b(mahallesi|mahalle|mah|mh)\\b\\.?( (?:mah|mh)\\b\\.?)?")
    private static let mahalleOncesi = kalip("\\b(?:\(YOL)|karsisi|arkasi|yani|ilcesi|beldesi|beld|mevki)\\b\\.?|,|\(KAPI) ?\\S+")
    private static let bitisikMahalle = kalip("^\\S*[a-z]mahalle(?:si)?\\b")
    private static let koy = kalip("^(?:\\S+ ){1,3}?koyu\\b(?! yolu)")
    private static let ilIlceBelde = kalip("^(?:\\S+ ili )?(?:\\S+(?: \\S+)? ilcesi )?(?:\\S+ (?:beldesi|beld\\.|kasabasi) )?")
    private static let sonNumara = kalip("(?:^| )\\d+ ?(?:[/\\-]\\S*|[a-z])?$")
    private static let bitisikNo = kalip("(?<=bulvari)no\\b")
    private static let parantez = kalip("\\([^)]*\\)|\\*")
    private static let boslukluNokta = kalip(" ([.,])(?![.\\d])")
    private static let bosluk = kalip("\\s+")

    /// Kalıplar sabittir ve testlerde açılır; bozuk bir kalıp ilk çalıştırmada görülür.
    private static func kalip(_ s: String) -> NSRegularExpression { try! NSRegularExpression(pattern: s) }

    private static func boy(_ s: String) -> Int { s.utf16.count }
    private static func parca(_ s: String, _ bas: Int, _ son: Int) -> String {
        (s as NSString).substring(with: NSRange(location: bas, length: son - bas))
    }
    private static func bul(_ r: NSRegularExpression, _ s: String) -> NSRange? {
        r.firstMatch(in: s, range: NSRange(location: 0, length: boy(s)))?.range
    }
    private static func sonuncu(_ r: NSRegularExpression, _ s: String) -> NSRange? {
        r.matches(in: s, range: NSRange(location: 0, length: boy(s))).last?.range
    }
    private static func degistir(_ r: NSRegularExpression, _ s: String, _ yeni: String) -> String {
        r.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: boy(s)), withTemplate: yeni)
    }
    private static func kirp(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    private static func rakam(_ c: Character) -> Bool { c >= "0" && c <= "9" }

    /// Bitişik yazılmış nokta ve virgülden sonra boşluk açar: "Mah.Tuna" -> "Mah. Tuna". Sayıların içi ("1.5") ayrılmaz.
    /// `kisaltmaKalir`: tek harfli kısaltmaların ("T.C.", "S.S.K.") içi de ayrılmaz.
    private static func noktalariAyir(_ s: String, kisaltmaKalir: Bool) -> String {
        let h = Array(s)
        func sozcukte(_ i: Int) -> Bool { i >= 0 && i < h.count && (h[i].isLetter || rakam(h[i])) }
        var b = ""
        for i in h.indices {
            b.append(h[i])
            guard h[i] == "." || h[i] == ",", i + 1 < h.count else { continue }
            let harf = h[i + 1].isLetter
            let sayi = rakam(h[i + 1]) && !(i > 0 && rakam(h[i - 1]))
            guard harf || sayi else { continue }
            if kisaltmaKalir, harf, h[i] == ".", i > 0, h[i - 1].isLetter, !sozcukte(i - 2), !sozcukte(i + 2) { continue }
            b.append(" ")
        }
        return b
    }

    /// Adresi mahalle ve sokağa ayırır. Kaynakta adresler elle yazılmıştır, sıra ve kısaltmalar değişir.
    private static func adresiAyir(_ adres: String) -> (mahalle: String?, sokak: String) {
        var a = degistir(parantez, duzle(adres), " ")
        if !a.unicodeScalars.contains(where: { $0.properties.isLowercase }) { a = buyukHarftenCevir(a) }
        a = kirp(degistir(bosluk, noktalariAyir(a, kisaltmaKalir: false), " "))
        if let n = bul(bitisikNo, katla(a)) { a = parca(a, 0, n.location) + " " + parca(a, n.location, boy(a)) }
        if let n = bul(ilIlceBelde, katla(a)) { a = parca(a, n.length, boy(a)) }
        let k = katla(a)

        guard let m = mahalleSozu.firstMatch(in: k, range: NSRange(location: 0, length: boy(k))) else {
            guard let bas = bul(bitisikMahalle, k) ?? bul(koy, k) else { return (nil, sokak(a)) }
            return (parca(a, 0, bas.length), sokak(parca(a, bas.length, boy(a))))
        }
        let soz = m.range
        var bas = 0
        if let once = sonuncu(mahalleOncesi, parca(k, 0, soz.location)) { bas = once.location + once.length }
        let ad = parca(a, bas, soz.location).trimmingCharacters(in: CharacterSet(charactersIn: " ,-.:"))
        // "Yeni Mahalle Mah." içinde ilk "Mahalle" adın parçasıdır.
        let ikinci = m.range(at: 2)
        let ilkSoz = m.range(at: 1)
        let tamAd = ikinci.location == NSNotFound ? ad : ad + " " + parca(a, ilkSoz.location, ilkSoz.location + ilkSoz.length)
        let sonra = parca(a, soz.location + soz.length, boy(a))
        let once = parca(a, 0, bas)
        // Bazı adreslerde sokak mahalleden önce yazılır.
        let yol = bul(yolSonu, katla(sonra)) == nil && bul(yolSonu, katla(once)) != nil ? once : sonra
        return (ad.isEmpty ? nil : tamAd + " Mah.", sokak(yol))
    }

    /// Kapı numarasını ve ondan sonrasını atar, cadde ya da sokak adıyla bitirir.
    private static func sokak(_ s: String) -> String {
        let k = katla(s)
        let kes = bul(kapi, k)?.location
        var son = kes ?? boy(k)
        if let yol = sonuncu(yolSonu, parca(k, 0, son)) {
            son = yol.location + yol.length
        } else if kes == nil, let n = bul(sonNumara, k) {
            son = n.location
        }
        var c = Substring(parca(s, 0, son).trimmingCharacters(in: CharacterSet(charactersIn: " ,-;/:")))
        while let ilk = c.first, ilk == "." || ilk == " " { c = c.dropFirst() }
        return String(c)
    }

    /// "GÖYNÜK MAH." -> "Göynük Mah."
    private static func buyukHarftenCevir(_ s: String) -> String {
        var b = ""
        var sozcukIci = false
        for c in s {
            if !sozcukIci { b.append(c) } else if c == "I" { b.append("ı") } else if c == "İ" { b.append("i") } else { b.append(c.lowercased()) }
            sozcukIci = c.isLetter
        }
        return b
    }
}
