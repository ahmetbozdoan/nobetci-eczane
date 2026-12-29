# Nöbet Botu Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 81 il ve KKTC'nin nöbetçi eczanelerini her gün kendi kendine toplayan, denetleyen ve tek JSON dosyası olarak sunan Node.js botu.

**Architecture:** GitHub Actions botu günde dört kez başlatır. Bot il sayfalarındaki `ld+json` verisini okur, denetler, önceki durumla birleştirir. Durum ve çıktı özel deponun `veri` dalında tutulur; `YAYIN` değişkeni `acik` olunca çıktı FTPS ile Alastyr'e de gider.

**Tech Stack:** Node.js 24, ESM (`.mjs`), `node --test`, yerleşik `fetch`. npm bağımlılığı yok. GitHub Actions, `curl` (FTPS).

**Spec:** `docs/superpowers/specs/2026-12-29-nobetci-eczane-design.md`

## Global Constraints

- Sabit gider ₺0. Hiçbir adım kişisel bilgisayara bağlı olamaz.
- Kaynak: `https://nobetcieczane.org/<kod>`. Çalışma başına il başına bir istek (geçici hatada bir tekrar), istekler arası 3 saniye, `User-Agent: NobetciEczaneBot/1.0`.
- 403, 429 ya da bot doğrulamasında çalışma durur; aşma denenmez.
- Yalnızca `ld+json` içindeki `Pharmacy` kayıtları okunur.
- Çalışma saatleri (Türkiye): 09:15 ve 17:30 tam; 10:15 ve 19:30 yalnızca eksik iller.
- Saatler dilim bilgisiyle saklanır (`+03:00`, KKTC'de `+02:00`) ve metin olarak değil an olarak karşılaştırılır.
- Yazılı izin gelmeden `YAYIN` değişkeni `acik` yapılmaz. Şifre depoya, günlüğe ya da sohbete yazılmaz.
- Testler ağa çıkmaz; şimdiki zaman her zaman parametre olarak verilir.

## Review Focus

1. KKTC kaydı (`+02:00`, konumsuz): kayıt korunur, bitişi doğru anda dolar. (Görev 1, 2)
2. İki eczaneli ilde bir eczanenin telefonu yok: il reddedilmez, `tel: null` olur. (Görev 2)
3. Pazardan pazartesiye sayı yarının altına düşer: il günlerce eski veride kalmaz. (Görev 2)
4. Bot 40. ilde engellenir: ilk 39 ilin verisi kaybolmaz. (Görev 3)
5. Sayfadaki bir `ld+json` bloğu bozuk ya da adda `&amp;` var: diğer kayıtlar okunur, ad düzgün görünür. (Görev 1)

## Dosyalar

| Dosya | Sorumluluk |
|---|---|
| `bot/iller.mjs` | 82 sayfanın sabit listesi |
| `bot/ayikla.mjs` | HTML'den eczane kayıtları |
| `bot/denetle.mjs` | Kabul/ret ve eskiyle birleştirme |
| `bot/cek.mjs` | Ağ isteği, engel algılama |
| `bot/calistir.mjs` | Akış, durum dosyası, API çıktısı, komut satırı |
| `bot/saglik.mjs` | Hata e-postasını tetikleyen çıkış kodu |
| `bot/yayinla.sh` | FTPS ile yükleme |
| `.github/workflows/nobet.yml` | Zamanlama |
| `bot/test/` | Testler ve `ornek/` altında gerçek sayfa örnekleri |

Ortak tipler:

```js
// Eczane: { il, ilce, ad, adres, tel: string|null, enlem: number|null, boylam: number|null, baslangic, bitis }
// IlDurumu: { guncellendi: string|null, sayilar: number[] /* en çok 7 */, ustUsteRet: number,
//             sonRet: { neden: string, sayi: number }|null, eczaneler: Eczane[] }
// Durum: { iller: { [kod]: IlDurumu } }
```

---

### Task 1: İl listesi ve ayıklama

**Files:**
- Create: `package.json` (`"type": "module"`, `"private": true`, `"engines": {"node": ">=24"}`, `"test": "node --test bot/test/*.test.mjs"`), `.gitignore` (`node_modules/`, `veri/`), `bot/iller.mjs`, `bot/ayikla.mjs`
- Test: `bot/test/ayikla.test.mjs`, `bot/test/ornek/{konya,kktc,ankara}.html`

**Interfaces:**
- Produces: `ILLER: { kod: string, ad: string, kaynak: 'var'|'yok' }[]`
- Produces: `ayikla(html: string, kod: string): { eczaneler: Eczane[], atilan: number, telsiz: number }`

- [ ] **Step 1: Depoyu ve örnekleri hazırla**

`git init -b main`. Üç sayfayı indir, yalnızca `<script type="application/ld+json">` bloklarını bırakıp `ornek/` altına kaydet. Örnekler 2026-12-29'da ölçülen sayılardan farklı bir güne aitse testteki sayıları örneğe göre yaz ve commit mesajında belirt.

- [ ] **Step 2: Başarısız testleri yaz**

```js
test('82 sayfa, kodlar tekil', () => {
  assert.equal(ILLER.length, 82);
  assert.equal(new Set(ILLER.map(i => i.kod)).size, 82);
  assert.equal(ILLER.find(i => i.kod === 'istanbul').ad, 'İstanbul');
  assert.equal(ILLER.find(i => i.kod === 'kktc').ad, 'KKTC');
});
test('Konya: 32 kayıt, 21 ilçe, alanlar dolu', () => {
  const { eczaneler, atilan } = ayikla(oku('konya'), 'konya');
  assert.equal(eczaneler.length, 32);
  assert.equal(atilan, 0);
  assert.equal(new Set(eczaneler.map(e => e.ilce)).size, 21);
  assert.deepEqual(eczaneler.find(e => e.ad === 'İşcan Eczanesi'), {
    il: 'konya', ilce: 'Akşehir', ad: 'İşcan Eczanesi',
    adres: 'Kileci Mah. Dr. Vahdi Yamalık Cad. No:8A', tel: '+903325027758',
    enlem: 38.35333, boylam: 31.420528,
    baslangic: '2026-12-29T18:00:00+03:00', bitis: '2026-12-30T08:30:00+03:00' });
});
test('KKTC: konum null, saat dilimi korunur', () => {
  const { eczaneler } = ayikla(oku('kktc'), 'kktc');
  assert.equal(eczaneler.length, 13);
  assert.ok(eczaneler.every(e => e.enlem === null && e.boylam === null && e.bitis.endsWith('+02:00')));
});
test('Ankara: telefonsuz kayıt tel null olur', () => {
  const s = ayikla(oku('ankara'), 'ankara');
  assert.equal(s.eczaneler.length, 47);
  assert.equal(s.telsiz, 1);
  assert.equal(s.eczaneler.filter(e => e.tel === null).length, 1);
});
```

`sayfa(...bloklar)` yardımcısıyla elle kurulan sayfalar için ayrıca:

| Test | Beklenen |
|---|---|
| bozuk JSON bloğu + geçerli blok | geçerli bloktaki kayıt döner |
| ad `A &amp; B Eczanesi` | `A & B Eczanesi` |
| adı ya da `validThrough` değeri olmayan kayıt | listede yok, `atilan` 1 |
| `latitude: 0, longitude: 0` | kayıt var, konum `null` |
| hiç `ld+json` yok | `{ eczaneler: [], atilan: 0, telsiz: 0 }` |

- [ ] **Step 3: Çalıştır, başarısız olduğunu gör.** Run: `npm test`. Expected: FAIL, `Cannot find module`.

- [ ] **Step 4: Uygula**

`ILLER` kodları `https://nobetcieczane.org/llms.txt` içindeki 81 il adresi ve `kktc`; hepsinde `kaynak: 'var'`. `Pharmacy` nesneleri iç içe her düzeyde aranır. Geçerli konum aralığı: enlem 34.5-42.5, boylam 25.5-45; dışı `null`.

- [ ] **Step 5: Çalıştır.** Run: `npm test`. Expected: PASS.

- [ ] **Step 6: Commit.** `git add package.json .gitignore bot docs && git commit -m "bot: il listesi ve ld+json ayıklama"`

---

### Task 2: Denetim ve birleştirme

**Files:**
- Create: `bot/denetle.mjs`
- Test: `bot/test/denetle.test.mjs`

**Interfaces:**
- Consumes: `ayikla` dönüş tipi, `Eczane`, `IlDurumu`
- Produces: `denetle(sonuc, onceki: IlDurumu|undefined, simdi: Date): { kabul: boolean, neden: null|'bos'|'gecmis'|'az'|'eksik' }`
- Produces: `birlestir(eski: Eczane[], yeni: Eczane[], simdi: Date): Eczane[]`
- Produces: `nobetGunu(e: Eczane): string` (`baslangic` değerinin ilk 10 karakteri)

- [ ] **Step 1: Başarısız testleri yaz**

`simdi`, aksi yazılmadıkça `2026-12-29T17:30:00+03:00`.

| Test | Beklenen |
|---|---|
| kayıt yok | `bos` |
| bütün bitişler `simdi`den önce | `gecmis` |
| gündüz 11:00, nöbetler 19:00'da başlıyor | kabul |
| bitiş `2026-12-30T00:00:00+02:00`, `simdi` `2026-12-30T00:30:00+03:00` | kabul (gerçek bitiş 01:00 +03:00) |
| `sayilar` [10,10,10], yeni 4 | `az` |
| `sayilar` [10,10,10], yeni 5 | kabul |
| `sayilar` [10,10,10], yeni 4, `onceki.sonRet` `{neden:'az', sayi:4}` | kabul (aynı sayı ikinci kez geldi) |
| `sayilar` [10,10,10], yeni 2, `onceki.sonRet` `{neden:'az', sayi:4}` | `az` |
| 2 kayıt, 1'i telefonsuz | kabul |
| 20 kayıt, 3'ü telefonsuz | `eksik` |
| 18 geçerli kayıt, `atilan` 3 | `eksik` |
| `onceki` `undefined`, 1 kayıt | kabul |

Birleştirme, `simdi` `2026-12-30T09:15:00+03:00`:

| Eski kayıt | Yeni veri | Sonuç |
|---|---|---|
| günü 29, bitiş 30 Aralık 19:00 | günü 30 olan kayıtlar | eski kayıt kalır |
| günü 29, bitiş 30 Aralık 08:30 | günü 30 olan kayıtlar | eski kayıt düşer |
| günü 30, yeni veride yok | günü 30 olan kayıtlar | eski kayıt düşer |

- [ ] **Step 2: Çalıştır.** Run: `npm test`. Expected: FAIL.

- [ ] **Step 3: Uygula**

Kurallar sırayla: `bos`, `gecmis`, `eksik`, `az`. `eksik`: `telsiz + atilan` en az 2 ve `eczaneler.length + atilan` toplamının %10'undan fazla. `az`: sayı, `sayilar` ortancasının yarısından küçük. Birleştirmede eski kayıt, bitişi `simdi`den sonraysa ve `nobetGunu` yeni verideki en erken günden önceyse kalır.

- [ ] **Step 4: Çalıştır.** Run: `npm test`. Expected: PASS.

- [ ] **Step 5: Commit.** `git commit -am "bot: veri denetimi ve nöbet dönemi birleştirme"` (yeni dosyaları önce `git add bot`)

---

### Task 3: Çekme, akış ve API çıktısı

**Files:**
- Create: `bot/cek.mjs`, `bot/calistir.mjs`, `bot/saglik.mjs`
- Test: `bot/test/calistir.test.mjs`

**Interfaces:**
- Consumes: `ILLER`, `ayikla`, `denetle`, `birlestir`, `nobetGunu`
- Produces: `class EngelHatasi extends Error`; `cekIl(kod, { fetch, bekle }): Promise<string>`
- Produces: `eksikIller(durum, iller, simdi): kod[]`
- Produces: `calistir({ mod: 'tam'|'eksik', durum, iller, cek, bekle, simdi: () => Date }): Promise<{ durum, ozet: { denenen: number, kabul: string[], ret: {kod, neden}[], engellendi: boolean } }>`
- Produces: `apiUret(durum, iller, simdi: Date)`: spec bölüm 4'teki biçim
- Produces: `sorunlar(durum, ozet): string[]`
- Komutlar: `node bot/calistir.mjs <tam|eksik> <klasör>` klasörde `durum.json`, `tum.json`, `ozet.json` yazar; `node bot/saglik.mjs <klasör>` sorun varsa yazdırıp 1 ile çıkar.

- [ ] **Step 1: Başarısız testleri yaz**

`cekIl` (sahte `fetch`):

| Yanıt | Beklenen |
|---|---|
| 200 | gövde döner, `User-Agent` `NobetciEczaneBot/1.0` |
| 403 ya da 429 | `EngelHatasi`, tek istek |
| 200 ya da 503, gövdede `challenges.cloudflare.com` ve `ld+json` yok | `EngelHatasi` |
| 500, sonra 200 | 10 saniye bekler, gövde döner |
| iki kez 500 | `EngelHatasi` olmayan hata |

`calistir`, üç sahte il (`a`, `b`, `c`):

| Durum | Beklenen |
|---|---|
| hepsi iyi | 3 kabul; istekler arasında `bekle(3000)`; `sayilar` güncel |
| `b` sırasında `EngelHatasi` | `a` kaydedilmiş, `c` hiç istenmemiş, `engellendi` true |
| `b` 500 verir | `a` ve `c` kabul; `b` ret, `neden: 'ag'`, eski kayıtları duruyor |
| `b` reddedilir | `ustUsteRet` 1 artar, `sonRet` yazılır; sonraki kabulde 0 ve `null` |
| `sayilar` 7 öğeli, yeni kabul | 7 öğe kalır, en eskisi düşer |
| `kaynak: 'yok'` olan il | istenmez |

`eksikIller`:

| `simdi` (+03:00) | İlin durumu | Eksik mi |
|---|---|---|
| 10:15 | `guncellendi` bugün 09:16, nöbet günü bugün | hayır |
| 10:15 | `guncellendi` dün 17:31 | evet |
| 10:15 | `guncellendi` bugün 09:16, en yeni nöbet günü dün | evet |
| 19:30 | `guncellendi` bugün 09:16 | evet |
| 19:30 | `guncellendi` bugün 17:31, nöbet günü bugün | hayır |

`apiUret`: bitmiş kayıt çıktıda yok; `kaynak: 'yok'` olan il `durum: 'yok'`; hiç çekilmemiş ilde `guncellendi: null`; anahtarlar spec bölüm 4 ile aynı.

`sorunlar`: `engellendi` ise dolu; bir ilde `ustUsteRet` 2 ise o ilin adını içerir; `ustUsteRet` 1 ise boş; `denenen` 0'dan büyük ve kabul yoksa dolu.

- [ ] **Step 2: Çalıştır.** Run: `npm test`. Expected: FAIL.

- [ ] **Step 3: Uygula**

`eksikIller` eşiği: Türkiye saatiyle 17:00'den önce bugün 09:00, sonra bugün 17:00. Türkiye günü `Date` + 3 saat ile hesaplanır, makinenin saat dilimine bakılmaz. İstek zaman aşımı 30 saniye. Dosyalar geçici adla yazılıp yeniden adlandırılır. `calistir.mjs` ret ya da engelde de dosyaları yazıp 0 ile çıkar; e-postayı `saglik.mjs` tetikler. Bozuk `durum.json` sessizce sıfırlanmaz, komut hata verir; dosya hiç yoksa boş durumla başlar.

- [ ] **Step 4: Çalıştır.** Run: `npm test`. Expected: PASS.

- [ ] **Step 5: Gerçek siteyle bir kez dene**

Run: `node bot/calistir.mjs tam veri` (yaklaşık 6 dakika, arka planda), sonra `node bot/calistir.mjs eksik veri`.
Expected: ilkinde `ozet.json` içinde `denenen` 82, `engellendi` false. İkincisinde yalnızca reddedilen iller denenir. `tum.json` boyutunu ve toplam kayıt sayısını rapora yaz.

- [ ] **Step 6: Commit.** `git add bot && git commit -m "bot: çekme akışı, API çıktısı ve sağlık denetimi"`

---

### Task 4: GitHub Actions ile kapalı deneme

**Files:**
- Create: `.github/workflows/nobet.yml`, `README.md` (komutlar, `veri` dalı, `YAYIN` değişkeni)

**Interfaces:**
- Consumes: Görev 3 komutları
- Produces: `veri` dalında `durum.json`, `tum.json`, `ozet.json`

- [ ] **Step 1: Kullanıcı onayı al**

Özel GitHub deposu açılması ve kodun gönderilmesi için kullanıcıya sor. Onaysız `gh repo create` ya da `git push` çalıştırma.

- [ ] **Step 2: İş akışını yaz**

- Zamanlama (UTC): `15 6 * * *` ve `30 14 * * *` `tam`; `15 7 * * *` ve `30 16 * * *` `eksik`. Mod `github.event.schedule` değerinden seçilir. `workflow_dispatch` için `mod` girdisi vardır.
- `permissions: contents: write`, `concurrency: nobet` (çalışanı iptal etmez), `timeout-minutes: 20`, Node 24.
- Adımlar: kodu al, `npm test`, `veri` dalını `veri/` klasörüne al (dal yoksa boş başlat), botu çalıştır, `veri` dalına commit ve push, `node bot/saglik.mjs veri`.
- Sağlık adımı en sondadır: iş başarısız görünse de veri kaydedilmiş olur ve GitHub e-posta atar.

- [ ] **Step 3: Özel depoyu aç, gönder, elle başlat**

Run: `gh workflow run nobet.yml -f mod=tam`, ardından `gh run watch`.
Expected: iş yeşil, `veri` dalında 82 illik `tum.json`. `engellendi` true ise dur: kaynak GitHub sunucularını kabul etmiyor demektir. Aşmayı deneme, kullanıcıya bildir.

- [ ] **Step 4: Hata e-postasını sına**

Geçici bir dalda `saglik.mjs` adımını başarısız yap ve elle başlat. Kullanıcıya e-postanın gelip gelmediğini sor. Zamanlanmış işin e-postası, zamanlamayı son değiştiren hesaba gider. Geçici dalı sil.

- [ ] **Step 5: Commit.** `git add .github README.md && git commit -m "bot: zamanlanmış çalışma ve kapalı deneme"`

---

### Task 5: Üç günlük doğrulama

**Files:**
- Create: `docs/deneme-raporu.md`

- [ ] **Step 1: Her gün kaydet.** `veri` dalı geçmişinden dört çalışmanın gerçek başlama saatini, reddedilen illeri ve nedenlerini, toplam kayıt sayısını yaz.

- [ ] **Step 2: Yenilenme saatini ölç.** 09:15 çalışmasında nöbet günü hâlâ dün olan illeri say. Bir günde 10'dan fazlaysa sabah saatini ileri almayı kullanıcıya öner.

- [ ] **Step 3: Elle karşılaştır.** Üç gün boyunca İstanbul, Ankara, İzmir, Konya ve Hakkâri'den birer ilçeyi e-Devlet sonucuyla karşılaştır: ad, telefon, nöbet saati. İzmir'i ayrıca `https://openapi.izmir.bel.tr/api/ibb/nobetcieczaneler` ile karşılaştır.
Expected: uyuşmazlık yok. Varsa nedeni bulunmadan Görev 6'ya geçilmez.

- [ ] **Step 4: Commit.** `git add docs && git commit -m "belge: üç günlük deneme raporu"`

---

### Task 6: pofitostudio.com'da yayın

**Ön şart:** site sahibinin yazılı izni ve Görev 5'in temiz bitmesi. İzin yoksa bu görev başlamaz.

**Files:**
- Create: `bot/yayinla.sh`, `bot/api.htaccess`
- Modify: `.github/workflows/nobet.yml`, `README.md`

**Interfaces:**
- Consumes: `veri/tum.json`; gizli değerler `FTP_KULLANICI`, `FTP_SIFRE`; depo değişkenleri `FTP_SUNUCU`, `YAYIN`

- [ ] **Step 1: Kullanıcı hazırlığı.** Kullanıcı Alastyr panelinde yalnızca `public_html/api/nobet` klasörünü gören bir FTP hesabı açar ve iki gizli değeri GitHub'a kendisi girer. Şifre sohbete yazılmaz.

- [ ] **Step 2: Yükleme betiği.** `bot/yayinla.sh <klasör>`: `tum.json` geçerli JSON değilse ya da `eczaneler` boşsa 1 ile çıkar. `v1/tum.json.yeni` olarak yükler, aynı bağlantıda `RNFR`/`RNTO` ile `v1/tum.json` yapar. `curl --ssl-reqd --netrc-file` kullanır; netrc geçici dosyadır, `chmod 600` alır, çıkışta silinir.

- [ ] **Step 3: Önbellek.** `bot/api.htaccess` dosyası `v1/.htaccess` olarak yüklenir: `tum.json` için `Cache-Control: public, max-age=600` ve `application/json; charset=utf-8`.

- [ ] **Step 4: İş akışına ekle.** `veri` push adımından sonra, sağlık adımından önce; koşul `vars.YAYIN == 'acik'`.

- [ ] **Step 5: Aç ve doğrula.** Kullanıcının onayıyla `YAYIN=acik` yap, elle başlat.
Run: `curl -sD - https://pofitostudio.com/api/nobet/v1/tum.json -o yayin.json`
Expected: 200, `max-age=600`, `yayin.json` ile `veri/tum.json` aynı. Ana sayfa hâlâ 200.

- [ ] **Step 6: Commit.** `git add bot .github README.md && git commit -m "bot: API'yi pofitostudio.com'a yükle"`
