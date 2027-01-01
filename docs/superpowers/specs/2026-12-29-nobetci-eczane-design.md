# Nöbetçi Eczane: tasarım

Tarih: 2026-12-29. Durum: onaylandı (2026-12-29).

İşaretler: **[K]** kullanıcının kararı, **[Ö]** Claude'un önerisi, **[?]** denemede ölçülecek.

## Amaç

- Gece ya da tatilde eczane arayan kişi, uygulamayı açınca en yakın açık nöbetçi eczaneyi görür, arar ya da yol tarifi alır.
- Reklam yok, kazanç hedefi yok **[K]**. Sabit gider ₺0 **[K]**.

## Kapsam dışı

- Reklam, satın alma, üyelik, kullanıcı takibi.
- İlaç arama, ilaç hatırlatma, bildirim, uygulama içi harita (ilk sürüm) **[Ö]**.

## Başarısızlık sayılacaklar

- Nöbeti bitmiş ya da yanlış eczaneyi açık göstermek. Boş ekran, yanlış eczaneden iyidir.
- Güncellemenin herhangi bir kişisel bilgisayara bağlı olması **[K]**.
- Kaynak siteyi yormak ya da bot korumasını aşmaya çalışmak.

## Yaklaşımlar

| Yol | Artı | Eksi | Sonuç |
|---|---|---|---|
| Ücretli API (Eczaneler.ORG, ₺1.000/yıl) | Hazır, 81 il | Gider var | Elendi **[K]** |
| Yalnız açık veri (İzmir) + e-Devlet yönlendirmesi | Lisansı açık, ₺0 | Tek il | Yedek plan |
| nobetcieczane.org'dan Node.js botu + pofitostudio.com API'si | 81 il, ₺0 | Yeniden yayımlama izni belirsiz, tek kaynak | **Seçildi [K]** |

## Doğrulanmış bilgiler (2026-12-29)

- `https://nobetcieczane.org/<il>` sayfasındaki `application/ld+json` içinde `Pharmacy` kayıtları var. Konya: 32 kayıt, 21 ilçe. Hepsinde ad, adres, telefon, `geo` ve `openingHoursSpecification` (`validFrom`, `validThrough`, +03:00) dolu.
- `https://nobetcieczane.org/llms.txt` 81 ilin tamamını ve KKTC'yi listeliyor (kalan adresler il sayfası değil). `robots.txt` yalnızca `?q=` aramalarını kapatıyor.
- Site, kaynağını e-Nabız olarak belirtiyor. Verinin yeniden yayımlanmasına dair bir şart bulunamadı. İletişim: `iletisim@nobetcieczane.org`.
- Site, listenin her sabah 09:00'da yenilendiğini yazıyor (`/sitene-ekle`). Yapay zekâ bağlantısı için sınırı IP başına dakikada 60 istek (`/yapay-zeka`).
- İncelenen Çankaya sayfasında yalnızca o günün nöbeti vardı.
- pofitostudio.com statik bir Vite sitesi. Hosting sunucusundaki `public_html` klasörüne FTPS ile yükleniyor. Yükleme betiği sunucudan dosya silmiyor.

## Yapı

```
Zamanlayıcı (sunucuda) -> Node.js botu -> kontrol -> JSON dosyaları -> pofitostudio.com/api/nobet/v1/
                                                                              |
                                                              telefon: indir, sakla, en yakını hesapla
```

### 1. Bot (`bot/`, Node.js)

- **Kaynak 1 Ocak 2027'de değişti.** nobetcieczane.org yerine resmî kaynaklar okunur: 54 il e-Devlet'teki TİTCK sorgusundan, İzmir, Trabzon, Kayseri ve Denizli büyükşehir belediyelerinin yayınından. Kalan 23 il ve KKTC için `durum` alanı `yok` olur, uygulama bu illerde listenin olmadığını yazar.
- İstanbul (eczacı odası sitesi oturum anahtarıyla korunuyor) ve Bursa (oda sitesi botlara 403 veriyor) yazılı izin olmadan alınmaz. e-Nabız'ın `robots.txt` dosyası sorguyu kapattığı için kullanılmaz.
- Kayseri ve Denizli listenin gününü yazmaz. Liste dünküyle aynıysa `bayat` sayılıp reddedilir; nöbet 18:00'de başlar sayılır. Bir kaynak botu reddederse yalnız o kaynak bırakılır.
- e-Devlet'te konum ayrı bir sayfadadır. Her eczanenin konumu bir kez sorulur ve `durum.json` içindeki `konumlar`da saklanır. İstekler arasında en az 1, iller arasında 3 saniye beklenir; bot kendini açık bir adla tanıtır.
- Her gün birkaç kez başlar; her çalışma yalnız o dilimde alınmamış illeri sorar. Akşam çalışması e-Devlet'ten yarının listesini de alır.
- 403 ya da bot doğrulaması gelirse durur, aşmayı denemez. 50 dakikayı aşarsa topladığını kaydedip durur.

### 2. Kontrol

Bir ilin yeni verisi şu durumlarda reddedilir ve o ilin eski kayıtları yerinde kalır:

- hiç kayıt yoksa ya da bütün nöbetler geçmişteyse (gündüz, henüz başlamamış nöbetler geçerlidir),
- kayıt sayısı, o ilin son 7 başarılı çekiminin ortancasının yarısından azsa (ikinci düşük sayı ilkine %25'ten yakınsa ya da gösterecek eski nöbet kalmadıysa kabul edilir; pazar ve bayram sonrası gerçek düşüşler takılı kalmasın),
- en az 2 kayıt ve kayıtların %10'undan fazlası atıldıysa,
- en az 5 kayıtta ve kayıtların yarısından fazlasında telefon yoksa.

Adı ya da nöbet saati olmayan, süresi 36 saati aşan ya da başka ile ait görünen kayıt atılır. İlçesi boş kayıt "Merkez" sayılır. Telefonu olmayan kayıt `tel: null` ile kalır, uygulama "Ara" düğmesini göstermez.

Kabul edilen yeni veri eskisinin yerine geçer. Tek istisna: önceki nöbet dönemine ait olup bitiş saati henüz gelmemiş kayıtlar, süreleri dolana kadar listede kalır. Aynı nöbet dönemi için her zaman yeni veri geçerlidir; kaynağın çıkardığı eczane bizde de çıkar.

Konumu olmayan (KKTC'nin tamamı) ya da Türkiye ve KKTC sınırları dışında görünen eczane listede kalır, mesafesi gösterilmez.
Üst üste iki çalışmada reddedilen il olursa ya da çalışma tümden başarısızsa geliştiriciye e-posta gider.

### 3. Nerede çalışır

- Alastyr paketinde Node.js yok **[K]**. Bot bu yüzden GitHub Actions'ta, GitHub'ın sunucusunda zamanlanmış iş olarak çalışır. Hiçbir kişisel bilgisayar gerekmez.
- Alastyr yalnızca hazır JSON dosyasını barındırır. Bot dosyayı FTPS ile yükler.
- Yükleme için yalnızca `api/nobet` klasörünü gören ayrı bir FTP hesabı kullanılır. Sitenin ana FTP hesabı GitHub'a konmaz. Hesabı ve GitHub gizli değerini kullanıcı oluşturur.
- Depo herkese açıktır **[K]** (2026-12-29); toplanan liste de `veri` dalında herkese açık olur. Açık depoda standart GitHub Actions kullanımı ücretsizdir.
- Son 7 çekimin kayıt sayıları ve son geçerli veri, deponun `veri` dalındaki `durum.json` içinde tutulur. Kapalı denemenin çıktısı da oradadır.
- GitHub zamanlanmış işleri geciktirebilir. Tekrar denemeleri ve uygulamadaki "son güncelleme" bilgisi bunu karşılar. Kaynağın GitHub sunucularından erişime izin verip vermediği ilk denemede ölçülür **[?]**.

### 4. API

Statik JSON. Ayrı veritabanı yok: veri günlük, küçük ve yalnızca okunuyor **[Ö]**.

Tek dosya: `/api/nobet/v1/tum.json`. Bütün iller bir arada olduğu için il sınırındaki kişi komşu ildeki daha yakın eczaneyi görür. Tahmini boyut 1.300 kayıt için 350 KB, sıkıştırılmış hali daha küçük.

```json
{
  "olusturuldu": "2026-12-29T17:36:40+03:00",
  "iller": [
    { "kod": "konya", "ad": "Konya", "durum": "var", "guncellendi": "2026-12-29T17:31:04+03:00" }
  ],
  "eczaneler": [
    {
      "il": "konya",
      "ilce": "Akşehir",
      "ad": "İşcan Eczanesi",
      "adres": "Kileci Mah. Dr. Vahdi Yamalık Cad. No:8A",
      "tel": "+903325027758",
      "enlem": 38.35333,
      "boylam": 31.420528,
      "baslangic": "2026-12-29T18:00:00+03:00",
      "bitis": "2026-12-30T08:30:00+03:00"
    }
  ]
}
```

- `durum`: `var` ya da `yok`. `yok` olan il için uygulama e-Devlet'e yönlendirir. Böylece kaynak değişirse uygulama güncellemesi gerekmez.
- Dosya önce geçici adla yazılır, sonra adı değiştirilir. Telefon yarım dosya okumaz.
- Önbellek süresi en çok 10 dakika.
- Bozucu değişiklik `v2` klasörüne çıkar.

### 5. Uygulama (Expo, önce Android, sonra iOS) [Ö]

```
+--------------------------------+
| Konya, Akşehir        [Değiştir]|
|                                |
|  İşcan Eczanesi      450 m     |
|  Şu an açık, 08:30'a kadar     |
|  Kileci Mah. Dr. Vahdi ...     |
|  [   ARA   ]  [ YOL TARİFİ ]   |
|                                |
|  Diğer nöbetçiler              |
|  ...                    2,1 km |
|  ...                    3,8 km |
|                                |
|  Son güncelleme 17:31          |
|  Gitmeden önce arayın          |
+--------------------------------+
```

- Konum izni ilk açılışta, nedeni bir cümleyle anlatılarak istenir. İzin verilmezse il ve ilçe seçilir, seçim hatırlanır.
- Konum telefondan çıkmaz. Mesafe bütün kayıtlar için telefonda hesaplanır.
- Elle seçimde ilin tamamı listelenir, seçilen ilçe üstte durur. İlçede nöbetçi yoksa bu yazılır ve ilin diğer ilçeleri gösterilir.
- Mesafe kuş uçuşudur ve öyle belirtilir. Yol tarifi telefonun harita uygulamasında açılır.
- Sıralama: önce şu an nöbette olanlar, mesafeye göre. Nöbeti henüz başlamamış olanlar ayrı başlıkta, "19:00'da başlıyor" yazısıyla.
- Bitiş saati geçmiş kayıt hiçbir zaman gösterilmez.
- O anda kimse nöbette değilse ana kart ilk başlayacak nöbeti gösterir: "Nöbet 18:00'de başlıyor". Altında "Nöbet saatleri dışında eczaneler normal mesaisinde olabilir, gitmeden arayın" yazar. Diğer eczanelerin açık olduğu iddia edilmez.
- Eski nöbet bitmiş, yeni liste henüz gelmemişse ve son güncelleme 26 saatten yeniyse "Bugünün listesi bekleniyor" yazılır. Daha eskiyse "Güncel liste alınamadı" yazılır. İkisinde de e-Devlet düğmesi bulunur (KKTC hariç).
- İnternet yoksa son indirilen liste aynı kurallarla gösterilir.
- Hakkında ekranı veri kaynağını ve resmî bir uygulama olmadığını yazar.

## İzin ve yayın şartı

- Kaynak sitenin `robots.txt` izni, verinin yeniden yayımlanmasına izin anlamına gelmez.
- İzin isteği ilk iş olarak gönderilir. Metni Claude hazırlar, kullanıcı gönderir.
- Yanıt gelene kadar bot denenir, ama API herkese açık adrese konmaz ve uygulama mağazaya çıkmaz **[Ö]**.
- Yanıt hiç gelmezse nasıl devam edileceğine kullanıcı karar verir.
- İzin verilmezse: İzmir açık verisi ve diğer iller için e-Devlet yönlendirmesi. İzmir için ayrı bir okuyucu o zaman yazılır; API biçimi aynı kaldığı için uygulama değişmez.

## Sınama

- Bot: kaydedilmiş gerçek sayfalarla ayıklama ve kontrol kuralları testleri; boş, bozuk ve yarım sayfa örnekleri.
- Uygulama: gece yarısını aşan nöbet, bitmiş nöbet, başlamamış nöbet, konumsuz eczane, internetsiz açılış.
- Yayından önce 3 gün boyunca en az 5 ilde e-Devlet sonuçlarıyla elle karşılaştırma. Bir uyuşmazlık bile nedeni bulunmadan geçilmez.

## Sıra

1. İzin isteği. Aynı anda bot, kontrol ve kapalı API denemesi (3 gün).
2. Android uygulaması.
3. İkon, Google Play hazırlığı ve yayın kontrolleri.

iOS sürümü ayrı bir plandır, Android yayınından sonra ele alınır.
