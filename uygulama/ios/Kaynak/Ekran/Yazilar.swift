import Foundation

/// Ekrandaki sabit yazılar; Android'deki strings.xml'in karşılığı. iPhone'da farklı olanlar ayrıca belirtilmiştir.
enum Yazilar {
    static let uygulamaAdi = "Nöbetçi Eczane"
    static let ucretsiz = "Ücretsiz ve reklamsız"
    static let haritayiBuyut = "Haritayı büyüt"
    static let haritaInternet = "Harita için internet gerekli"

    static let enYakin = "En yakın nöbetçi eczane"
    static func mahalleyeEnYakin(_ m: String) -> String { "\(m) mahallesine en yakın nöbetçi eczane" }
    static func ilcedeSayi(_ i: String, _ n: Int) -> String { "\(i) ilçesinde \(n) nöbetçi eczane" }
    static func yerdeSayi(_ y: String, _ n: Int) -> String { "\(y): \(n) nöbetçi eczane" }
    static func ilcedeYok(_ i: String) -> String { "\(i) ilçesinde nöbetçi eczane yok. En yakınlar:" }
    static let simdiYok = "Şu an yakında nöbetçi eczane yok"
    static let mesaiNotu = "Nöbet saatleri dışında eczaneler normal mesaisinde olabilir, gitmeden arayın."
    static let kusUcusu = "kuş uçuşu"
    static let aracla = "araçla"
    static let yolTarifi = "Yol tarifi al"
    static let eczaneyiAra = "Eczaneyi ara"
    static let enYakinOtuz = "En yakın 30"
    static let baskaYereBak = "Başka yere bak"
    static let degistir = "Değiştir"

    static let konumYokBaslik = "Size en yakın eczaneyi bulalım"
    // iPhone'da yolu Apple hesaplar.
    static let konumYokMetin = "En yakın nöbetçi eczaneyi göstermek için konumunuzu kullanırız. Araçla uzaklığı bulmak için konumunuz Apple’ın harita servisine gönderilir; bunu Hakkında ekranından kapatabilirsiniz."
    static let konumAyarMetin = "Konum izni kapalı. “Konumumu kullan” düğmesi ayarları açar: Konum, Uygulamayı Kullanırken."
    static let konumBulunamadiBaslik = "Konumunuz bulunamadı"
    static let konumBulunamadiMetin = "Telefonunuzun konumu kapalı olabilir. Yerinizi kendiniz de seçebilirsiniz."
    static let konumAraniyor = "Konumunuz bulunuyor…"
    static let konumumuKullan = "Konumumu kullan"
    static let konumumuTekrarBul = "Konumumu tekrar bul"
    static let yerSec = "İlçe veya mahalle seç"

    static let listeAliniyor = "Liste alınıyor…"
    static let listeBekleniyor = "Bugünün listesi henüz gelmedi"
    static let ilListesiYok = "Bu ilin listesi henüz yok"
    static let ilListesiYokMetin = "Aldığımız kaynaklar bu ilin nöbetçi eczanelerini vermiyor. Eczacı odasının sitesine bakın."
    static let listeAlinamadi = "Güncel liste alınamadı"
    static let internetYok = "İnternet bağlantınızı kontrol edip tekrar deneyin."
    static let internetYokBaslik = "İnternet bağlantısı yok"
    static let internetYokMetin = "Bağlantı gelince liste kendiliğinden açılır."
    static let tekrarDene = "Tekrar dene"
    static let eDevlet = "e-Devlet’te bak"

    static let geri = "Geri"
    static let yerAra = "İl, ilçe veya mahalle ara"
    static let secimiSil = "Seçimi sil"
    static let yaziyiSil = "Yazıyı sil"
    static let konumumaDon = "Konumuma dön"
    static let yerimeDon = "Seçtiğim yere dön"
    static let yaklastir = "Yaklaştır"
    static let uzaklastir = "Uzaklaştır"

    static func buAlanda(_ n: Int) -> String { "Bu alanda \(n) nöbetçi eczane" }
    static let buAlandaYok = "Bu alan için listemizde nöbetçi eczane yok."
    static func enYakininiGoster(_ ad: String) -> String { "En yakınını göster: \(ad)" }
    static func enYakinSayi(_ n: Int) -> String { "En yakın \(n) nöbetçi eczane" }
    static let uzaklikKonumdan = "Bulunduğunuz yerden araçla"
    static func uzaklikMahalleden(_ m: String) -> String { "\(m) mahallesinden araçla" }
    static let uzaklikKonuma = "Bulunduğunuz yere kuş uçuşu"
    static func uzaklikMahalleye(_ m: String) -> String { "\(m) mahallesine kuş uçuşu" }
    static let mahalleSirasi = "İlçe ve mahalle adına göre sıralı"
    static let listeyiBuyut = "Listeyi büyüt"
    static let haritayiGoster = "Haritayı göster"
    static let haritadakileriGoster = "Haritadakileri göster"
    static let enYakinOtuzuGoster = "En yakın 30 eczaneyi göster"
    static let sonraBaslayacak = "Nöbeti sonra başlayacaklar"

    static let listeyeDon = "Listeye dön"
    // Apple süreyi nasıl hesapladığını söylemez; "trafiği hesaba katmaz" denemez.
    static let sureNotu = "Süre tahminidir, trafiğe göre değişebilir."
    static let adres = "Adres"
    static let telefon = "Telefon"
    static let telefonYok = "Kayıtlı telefon yok"
    static let onceArayin = "Gitmeden önce arayın."
    static let uygulamaYok = "Bunu açacak bir uygulama bulunamadı."
    static let tamam = "Tamam"

    static let bulundugumYer = "Bulunduğum yer"
    static let sonBakilanlar = "Son bakılanlar"
    static let iller = "İller"
    static func ilIlceleri(_ i: String) -> String { "\(i) ilçeleri" }
    static func ilceMahalleleri(_ i: String) -> String { "\(i) mahalleleri" }
    static func ilinTamami(_ i: String) -> String { "\(i) ilinin tamamı" }
    static func ilceninTamami(_ i: String) -> String { "\(i) ilçesinin tamamı" }
    static func ilceAdi(_ i: String) -> String { "\(i) ilçesi" }
    static func ilAdi(_ i: String) -> String { "\(i) ili" }
    static func nobetciSayisi(_ n: Int) -> String { n == 0 ? "nöbetçi yok" : "\(n) nöbetçi" }
    static let yerBulunamadi = "Bu adda bir yer bulunamadı. İlçe adını yazmayı deneyin."
    static let yerlerAciliyor = "Yer listesi açılıyor…"

    static let hakkinda = "Hakkında"
    static let hakkindaUcretsiz = "Bu uygulama ücretsiz ve reklamsızdır. Üyelik istemez, kullanımınızı izlemez."
    static let hakkindaResmiBaslik = "Resmî bir uygulama değildir"
    static let hakkindaResmi = "Bir devlet kurumuna ya da eczacı odasına bağlı değildir. Listede hata olabilir. Gitmeden önce eczaneyi arayın."
    static let hakkindaKaynakBaslik = "Listenin kaynağı"
    static let hakkindaKaynak = "Nöbetçi eczaneler, Sağlık Bakanlığı’na bağlı TİTCK’nın e-Devlet’teki sorgusundan ve İzmir, Trabzon, Kayseri ve Denizli büyükşehir belediyelerinin yayınlarından alınır. Bu kaynaklarda bulunmayan illerin listesi yoktur."
    static let hakkindaKonumBaslik = "Konumunuz"
    static let hakkindaKonum = "Araçla kaç km ve kaç dakika olduğunu bulmak için konumunuz Apple’ın harita servisine gönderilir. Bir mahalle seçerseniz onun yeri gönderilir."
    static let aracAnahtari = "Araçla uzaklığı hesapla"
    static let aracAnahtariNot = "Kapatırsanız yol hesabı için konumunuz gönderilmez, uzaklıklar telefonunuzda kuş uçuşu hesaplanır."
    static let hakkindaBolge = "Bizim sunucumuza konumunuz da aradığınız yer de gönderilmez. Haritada bakılan bölgenin parçaları Apple’dan istenir, bu yüzden Apple hangi bölgeye bakıldığını görebilir."
    static let hakkindaHaritaBaslik = "Harita ve yer adları"
    static let hakkindaHarita = "Harita ve yol hesabı: Apple Haritalar. İl, ilçe ve mahalle listesi: © OpenStreetMap katkıda bulunanları (ODbL)."
    static let gizlilik = "Gizlilik politikası"
    static let osmLisansi = "OpenStreetMap lisansı"
    static func surum(_ s: String) -> String { "Sürüm \(s)" }

    // --- Uzaklık ---

    private static let bolunmez = "\u{00a0}"

    /// Büyük sayının yanında: "km, araçla 3 dk" ya da "km kuş uçuşu".
    static func kmSozu(_ y: Yakin) -> String {
        guard let yol = y.yol else { return "km kuş uçuşu" }
        return "km, araçla" + bolunmez + Yazi.sure(yol.saniye).replacingOccurrences(of: " ", with: bolunmez)
    }

    /// Ayrıntıda: "1,8 km, araçla 3 dk" ya da "0,7 km kuş uçuşu".
    static func uzaklik(_ y: Yakin) -> String? {
        if let yol = y.yol { return Yazi.km(yol.km) + " km, araçla" + bolunmez + Yazi.sure(yol.saniye) }
        guard let km = y.km else { return nil }
        return Yazi.km(km) + " km kuş uçuşu"
    }

    /// Uzaklığın ekran okuyucuya söylenişi.
    static func okunur(_ y: Yakin) -> String? {
        if let yol = y.yol { return "araçla \(Yazi.km(yol.km)) kilometre, \(Yazi.sureOkunur(yol.saniye))" }
        guard let km = y.km else { return nil }
        return "\(Yazi.km(km)) kilometre kuş uçuşu"
    }
}
