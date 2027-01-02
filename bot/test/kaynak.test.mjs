import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cekIl } from '../cek.mjs';
import { edevletCek, konumAnahtari, tabloOku } from '../edevlet.mjs';
import { enabizOku } from '../enabiz.mjs';
import { EngelHatasi } from '../iste.mjs';
import { yedekOku } from '../yedek.mjs';
import { basHarf, eczaneAdi, telefon } from '../metin.mjs';

// Örnek kayıtlar uydurmadır; biçim kaynaktaki gibidir (kapanmayan hücreler dahil).
const satir = (ek = {}) => {
  const e = { ilce: 'Merkez', ad: 'ÖRNEK', adres: 'Deneme Mahallesi No:1', tel: '0 - (458) 000 - 0000', bas: '08:30 01/01/2027', bit: '08:30 02/01/2027', durum: 'Onaylanmış', sira: 0, ...ek };
  return `<tr> <td>${e.ilce}</td> <td>${e.ad}</td> <td>${e.adres}</td> <td>${e.tel} <td>${e.bas} <td>${e.bit}</td>
    <td> <span class="dotted green"> ${e.durum}</span> </td> <td><a href="/x?harita=Goster&index=${e.sira}">Haritada Göster</a> </td> </tr>`;
};
const tablo = (...s) => `<table id="searchTable" class="resultTable"><thead><tr><th>İlçe</th></tr></thead> <tbody> ${s.join('')} </tbody></table>`;
const harita = (ad, lat = 40.25, lon = 40.22) => `var latti = parseFloat(${lat}); var longi = parseFloat(${lon}); var pharmacyName = '${ad}';`;
const FORM = `<input type="radio" name="nobetTarihi" value="01/01/2027" /><input type="radio" name="nobetTarihi" value="02/01/2027" />
  <input type="hidden" name="token" value="{form}" />`;
const KUYRUK = `<body data-token="{kuyruk}"><div class="asyncRequired"></div>
  <script>var URL = '/saglik?nobetci=Eczaneler&submit'; var redirectURL = 'abc=';</script>`;
const BAYBURT = { kod: 'bayburt', plaka: 69, kaynak: 'edevlet' };

function ortam(yanitlar, ek = {}) {
  const cagri = [];
  const beklemeler = [];
  return {
    cagri, beklemeler, konumlar: {}, telefonlar: {}, yarin: false, engelli: new Set(), esi: () => undefined,
    simdi: () => new Date('2027-01-01T12:00:00+03:00'),
    bekle: async (ms) => { beklemeler.push(ms); },
    fetch: async (url, { method, headers, body }) => {
      cagri.push({ url, method, headers, veri: body && Object.fromEntries(body) });
      const y = yanitlar[cagri.length - 1];
      if (y === undefined) throw new Error(`beklenmeyen istek: ${url}`);
      const [status, govde = '', baslik = {}] = typeof y === 'string' ? [200, y] : y;
      return new Response(govde, { status, headers: baslik });
    },
    ...ek,
  };
}

test('e-Devlet: form, yönlendirme, kuyruk, liste ve konum', async () => {
  const o = ortam([
    [200, FORM, { 'set-cookie': 'oturum=1; path=/' }],
    [302, '', { location: '/saglik?nobetci=Eczaneler' }],
    KUYRUK,
    '{"requestStatus":"RESUMING"}',
    '{"requestStatus":"FINISHED"}',
    tablo(satir()),
    harita('ÖRNEK'),
  ]);
  const sonuc = await edevletCek(BAYBURT, o);
  assert.deepEqual(sonuc, {
    eczaneler: [{
      il: 'bayburt', ilce: 'Merkez', ad: 'Örnek Eczanesi', adres: 'Deneme Mahallesi No:1', tel: '+904580000000',
      enlem: 40.25, boylam: 40.22, baslangic: '2027-01-01T08:30:00+03:00', bitis: '2027-01-02T08:30:00+03:00',
    }],
    atilan: 0, yarin: [],
  });
  assert.equal(o.cagri[0].headers['User-Agent'], 'NobetciEczaneBot/1.0');
  assert.deepEqual([o.cagri[1].method, o.cagri[1].veri.ilkod, o.cagri[1].veri.nobetTarihi, o.cagri[1].veri.token], ['POST', '69', '01/01/2027', '{form}']);
  assert.equal(o.cagri[2].method, 'GET');
  assert.ok(o.cagri.slice(1).every((c) => c.headers.Cookie === 'oturum=1'));
  assert.equal(o.cagri[3].url, 'https://www.turkiye.gov.tr/saglik?nobetci=Eczaneler&submit');
  assert.deepEqual(o.cagri[3].veri, { ajax: '1', asyncQueue: '', token: '{kuyruk}', redirectURL: 'abc=' });
});

test('e-Devlet: bilinen konum yeniden sorulmaz, yarın ayrı döner', async () => {
  const yarinki = tablo(satir({ ad: 'İKİNCİ', bas: '08:30 02/01/2027', bit: '08:30 03/01/2027' }));
  const o = ortam([FORM, tablo(satir()), FORM, yarinki, harita('İKİNCİ')], { yarin: true });
  o.konumlar[konumAnahtari({ il: 'bayburt', ilce: 'Merkez', ad: 'Örnek Eczanesi', adres: 'Deneme Mahallesi No:1' })] = [40.1, 40.2];
  const { eczaneler, yarin } = await edevletCek(BAYBURT, o);
  assert.equal(eczaneler[0].enlem, 40.1);
  assert.deepEqual(yarin.map((e) => [e.ad, e.enlem]), [['İkinci Eczanesi', 40.25]]);
  assert.equal(o.cagri[3].veri.nobetTarihi, '02/01/2027');
  assert.equal(Object.keys(o.konumlar).length, 2);
});

test('e-Devlet: başka eczanenin haritası ve kutu dışı konum kullanılmaz', async () => {
  for (const sayfa of [harita('BAŞKA'), harita('ÖRNEK', 0, 0), 'boş']) {
    const o = ortam([FORM, tablo(satir()), sayfa]);
    const { eczaneler } = await edevletCek(BAYBURT, o);
    assert.deepEqual([eczaneler[0].enlem, eczaneler[0].boylam], [null, null]);
    assert.deepEqual(o.konumlar, {});
  }
});

test('e-Devlet: boş liste hata değildir, tanınmayan sayfa hatadır', () => {
  assert.deepEqual(tabloOku('Seçilen zaman aralığı için nöbetçi eczane bulunamadı.', 'x'), { eczaneler: [], atilan: 0 });
  assert.throws(() => tabloOku('<p>Sistemde teknik aksaklık</p>', 'x'), /tablo yok/);
});

test('e-Devlet: onaysız, adsız, saati bozuk ve 36 saatten uzun nöbet atılır', () => {
  const { eczaneler, atilan } = tabloOku(tablo(
    satir(), satir({ durum: 'Beklemede' }), satir({ ad: '' }), satir({ bit: '?' }),
    satir({ bit: '23:00 02/01/2027' }), satir({ bit: '08:00 01/01/2027' }),
  ), 'x');
  assert.deepEqual([eczaneler.length, atilan], [1, 5]);
});

test('çekme: 403, 429 ve bot doğrulaması engeldir, tekrar denenmez', async () => {
  for (const y of [[403], [429], [200, '<script src="https://challenges.cloudflare.com/x"></script>']]) {
    const o = ortam([y]);
    await assert.rejects(edevletCek(BAYBURT, o), EngelHatasi);
    assert.equal(o.cagri.length, 1);
  }
});

test('çekme: başka siteye yönlendirme izlenmez', async () => {
  const disari = [302, '', { location: 'https://example.com/' }];
  await assert.rejects(edevletCek(BAYBURT, ortam([disari])), /HTTP 302/);
});

test('çekme: bitmeyen kuyruk bırakılır', async () => {
  const o = ortam([FORM, KUYRUK, ...Array(15).fill('{"requestStatus":"RESUMING"}')]);
  await assert.rejects(edevletCek(BAYBURT, o), /kuyruğu bitmedi/);
});

const nSatir = (ek = {}) => {
  const e = { ilce: 'MERKEZ', ad: '&#xD6;RNEK', adres: 'DENEME MAHALLES&#x130; NO:1', lat: '40.25', bas: '01-01-2027', s: '08:30', bit: '02-01-2027', ...ek };
  return `<tr onclick="javascript:initEczaneMap('${e.lat}', '40.22', 'X', 'Y');" onmouseover="this.style.cursor='pointer';"> <td>${e.ilce}</td>
    <td>${e.ad}</td> <td>${e.adres} </td> <td>${e.bas} <br /> ${e.s} </td> <td>${e.bit} <br /> 08:30</td> </tr>`;
};
const nTablo = (...s) => `<table id="tblnEczaneler"><thead><tr><th>x</th></tr></thead> <tbody> ${s.join('')} </tbody></table>`;

test('e-Nabız: kayıt çevrilir, saati bozuk ve adsız kayıt atılır', () => {
  const { eczaneler, atilan } = enabizOku(nTablo(nSatir(), nSatir({ bit: '?' }), nSatir({ ad: '' }), nSatir({ bit: '05-01-2027' }), nSatir({ lat: '0' })), 'bayburt');
  assert.deepEqual(eczaneler[0], {
    il: 'bayburt', ilce: 'Merkez', ad: 'Örnek Eczanesi', adres: 'Deneme Mahallesi No:1', tel: null, enlem: 40.25, boylam: 40.22,
    baslangic: '2027-01-01T08:30:00+03:00', bitis: '2027-01-02T08:30:00+03:00',
  });
  assert.deepEqual([eczaneler.length, atilan, eczaneler[1].enlem], [2, 3, null]);
  assert.deepEqual(enabizOku(nTablo(), 'x').eczaneler, []);
  assert.throws(() => enabizOku('<p>bakım</p>', 'x'), /tablo yok/);
});

test('birleştirme: konum e-Nabız, telefon e-Devlet; harita sorulmaz, eksik eczane eklenir', async () => {
  const o = ortam([nTablo(nSatir(), nSatir({ ad: 'YALNIZ NABIZ', adres: 'B' })), FORM, tablo(satir())]);
  const { eczaneler } = await cekIl(BAYBURT, o);
  assert.deepEqual(eczaneler.map((e) => [e.ad, e.tel, e.enlem]), [['Örnek Eczanesi', '+904580000000', 40.25], ['Yalnız Nabız Eczanesi', null, 40.25]]);
  assert.match(o.cagri[0].url, /ilKodu=69&ilceKodu=Tumu&nobetGunu=0$/);
});

test('birleştirme: adı farklı yazılmış aynı adres tek eczanedir', async () => {
  const o = ortam([nTablo(nSatir({ ad: 'YENİ ÖRNEK' })), FORM, tablo(satir())]);
  assert.deepEqual((await cekIl(BAYBURT, o)).eczaneler.map((e) => e.ad), ['Örnek Eczanesi']);
});

test('birleştirme: adı ve adresi az farklı yazılmış, aynı yerdeki eczane tektir; komşu eczane ayrı kalır', async () => {
  const ayni = (ad) => nSatir({ ad, adres: 'BAŞKA YAZIM' });
  for (const ad of ['VERESELİ ÖRNEK', 'ÖRNNEK', 'ÖRNEK ERCZANESİ', 'ECZANE ÖRNEK']) {
    const o = ortam([nTablo(ayni(ad)), FORM, tablo(satir()), harita('ÖRNEK')]);
    assert.deepEqual((await cekIl(BAYBURT, o)).eczaneler.map((e) => e.ad), ['Örnek Eczanesi'], ad);
  }
  const komsu = ortam([nTablo(ayni('HAYAT')), FORM, tablo(satir()), harita('ÖRNEK')]);
  assert.equal((await cekIl(BAYBURT, komsu)).eczaneler.length, 2);
  const uzak = ortam([nTablo(nSatir({ ad: 'VERESELİ ÖRNEK', adres: 'B', lat: '40.35' })), FORM, tablo(satir()), harita('ÖRNEK')]);
  assert.equal((await cekIl(BAYBURT, uzak)).eczaneler.length, 2);
});

test('birleştirme: e-Nabız yarın sayfasındaki bugünkü kayıtlar yarına yazılmaz', async () => {
  const yarinki = nSatir({ ad: 'YARIN', adres: 'C', bas: '02-01-2027', bit: '03-01-2027' });
  const o = ortam([nTablo(nSatir()), nTablo(nSatir(), yarinki)], { yarin: true });
  const s = await cekIl({ ...BAYBURT, kaynak: 'enabiz' }, o);
  assert.deepEqual([s.eczaneler.map((e) => e.ad), s.yarin.map((e) => e.ad)], [['Örnek Eczanesi'], ['Yarın Eczanesi']]);
});

test('birleştirme: bir kaynak düşerse öbürü yeter, geçici hatada 10 saniye sonra bir tekrar', async () => {
  const o = ortam([[500], [500], FORM, tablo(satir()), harita('ÖRNEK')]);
  assert.equal((await cekIl(BAYBURT, o)).eczaneler.length, 1);
  assert.equal(o.beklemeler[0], 10_000);
  assert.equal(o.engelli.size, 0);
  await assert.rejects(cekIl({ ...BAYBURT, kaynak: 'enabiz' }, ortam([[500], [500]])), /yanıt vermedi/);
});

test('birleştirme: e-Devlet’ten görülen telefon sonra da kullanılır', async () => {
  const o = ortam([nTablo(nSatir()), FORM, tablo(satir()), nTablo(nSatir()), FORM, tablo()]);
  await cekIl(BAYBURT, o);
  assert.deepEqual((await cekIl(BAYBURT, o)).eczaneler.map((e) => e.tel), ['+904580000000']);
});

test('birleştirme: engelleyen kaynağa bir daha gidilmez', async () => {
  const o = ortam([[403], FORM, tablo(satir()), harita('ÖRNEK'), FORM, tablo(satir())]);
  await cekIl(BAYBURT, o);
  assert.deepEqual([...o.engelli], ['enabiz']);
  await cekIl(BAYBURT, o);
  assert.equal(o.cagri.filter((c) => c.url.includes('enabiz')).length, 1);
});

const yKayit = (ek = {}) => ({
  '@type': 'Pharmacy', name: 'Yedek Eczanesi', telephone: '+904320000000', geo: { latitude: 38.5, longitude: 43.4 },
  address: { streetAddress: 'Deneme Mah. No:1', addressLocality: 'İpekyolu', addressRegion: 'Bayburt' },
  openingHoursSpecification: { validFrom: '2027-01-01T08:30:00+03:00', validThrough: '2027-01-02T08:30:00+03:00' }, ...ek,
});
const ySayfa = (...k) => `<script type="application/ld+json">${JSON.stringify({ '@graph': k })}</script>`;
const VAN = { kod: 'bayburt', plaka: 69, kaynak: 'yedek' };

test('yedek: kayıt çevrilir; başka ilin, saati bozuk ve adsız kayıt atılır', () => {
  const { eczaneler, atilan } = yedekOku(ySayfa(yKayit(), yKayit({ name: '' }), yKayit({ address: { addressRegion: 'Van' } }),
    yKayit({ openingHoursSpecification: { validFrom: '2027-01-01T08:30:00', validThrough: '2027-01-02T08:30:00' } }),
    yKayit({ geo: null, telephone: null, address: { addressLocality: '' } })), 'bayburt');
  assert.deepEqual(eczaneler[0], {
    il: 'bayburt', ilce: 'İpekyolu', ad: 'Yedek Eczanesi', adres: 'Deneme Mah. No:1', tel: '+904320000000', enlem: 38.5, boylam: 43.4,
    baslangic: '2027-01-01T08:30:00+03:00', bitis: '2027-01-02T08:30:00+03:00',
  });
  assert.deepEqual([eczaneler.length, atilan, eczaneler[1].ilce, eczaneler[1].tel, eczaneler[1].enlem], [2, 3, 'Merkez', null, null]);
});

test('yedek: resmî kaynakta olmayan il yalnız yedekten okunur', async () => {
  const o = ortam([ySayfa(yKayit())]);
  assert.deepEqual((await cekIl(VAN, o)).eczaneler.map((e) => e.ad), ['Yedek Eczanesi']);
  assert.deepEqual(o.cagri.map((c) => c.url), ['https://nobetcieczane.org/bayburt']);
  await assert.rejects(cekIl(VAN, ortam([[302, '', { location: '/van' }], 'x', [302, '', { location: '/van' }], 'x'])), /yanıt vermedi/);
});

test('yedek: resmî liste boş, bitmiş ya da ilçeleri eksikse yedek kullanılır; yeterliyse siteye gidilmez', async () => {
  const il = { ...BAYBURT, kaynak: 'enabiz' };
  const adlar = async (o, i = il) => (await cekIl(i, o)).eczaneler.map((e) => e.ad);
  assert.deepEqual(await adlar(ortam([nTablo(), ySayfa(yKayit())])), ['Yedek Eczanesi']);
  assert.deepEqual(await adlar(ortam([nTablo(nSatir({ bas: '30-12-2026', bit: '31-12-2026' })), ySayfa(yKayit())])), ['Yedek Eczanesi']);
  assert.deepEqual(await adlar(ortam([[500], [500], ySayfa(yKayit())])), ['Yedek Eczanesi']);
  const ikinci = yKayit({ name: 'İkinci Eczanesi', address: { addressLocality: 'Demirözü' } });
  const dort = yKayit({ name: 'Üçüncü Eczanesi', address: { addressLocality: 'Aydıntepe' } });
  assert.equal((await adlar(ortam([nTablo(nSatir()), ySayfa(yKayit(), ikinci, dort)]), { ...il, ilceSayisi: 5 })).length, 3);
  const yeter = ortam([nTablo(nSatir())]);
  assert.deepEqual(await adlar(yeter), ['Örnek Eczanesi']);
  assert.equal(yeter.cagri.length, 1);
});

test('yedek: o da eksikse ya da yanıt vermezse resmî liste kalır', async () => {
  const il = { ...BAYBURT, kaynak: 'enabiz', ilceSayisi: 5 };
  for (const y of [[ySayfa(yKayit())], [[403]]]) {
    const o = ortam([nTablo(nSatir()), ...y]);
    assert.deepEqual((await cekIl(il, o)).eczaneler.map((e) => e.ad), ['Örnek Eczanesi']);
  }
});

test('metin: Türkçe büyük harf, ad ve telefon', () => {
  assert.equal(basHarf('IŞIK İNCİ'), 'Işık İnci');
  assert.equal(basHarf('Dr.Ülkü NO:1'), 'Dr.Ülkü NO:1');
  assert.equal(eczaneAdi('A &amp; B'), 'A & B Eczanesi');
  assert.equal(eczaneAdi('PINAR ECZANESİ'), 'Pınar Eczanesi');
  assert.equal(eczaneAdi(' '), '');
  assert.deepEqual(['0 - (553) 000 - 0000', '905530000000', '0232 000', null].map(telefon), ['+905530000000', '+905530000000', null, null]);
});
