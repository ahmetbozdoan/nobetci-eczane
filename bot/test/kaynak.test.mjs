import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cekIl } from '../cek.mjs';
import { konumAnahtari, tabloOku } from '../edevlet.mjs';
import { EngelHatasi } from '../iste.mjs';
import { ilcesi, izmirOku } from '../izmir.mjs';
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
    cagri, beklemeler, konumlar: {}, yarin: false,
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
  const sonuc = await cekIl(BAYBURT, o);
  assert.deepEqual(sonuc, {
    eczaneler: [{
      il: 'bayburt', ilce: 'Merkez', ad: 'Örnek Eczanesi', adres: 'Deneme Mahallesi No:1', tel: '+904580000000',
      enlem: 40.25, boylam: 40.22, baslangic: '2027-01-01T08:30:00+03:00', bitis: '2027-01-02T08:30:00+03:00',
    }],
    atilan: 0, telsiz: 0, yarin: [],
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
  const { eczaneler, yarin } = await cekIl(BAYBURT, o);
  assert.equal(eczaneler[0].enlem, 40.1);
  assert.deepEqual(yarin.map((e) => [e.ad, e.enlem]), [['İkinci Eczanesi', 40.25]]);
  assert.equal(o.cagri[3].veri.nobetTarihi, '02/01/2027');
  assert.equal(Object.keys(o.konumlar).length, 2);
});

test('e-Devlet: başka eczanenin haritası ve kutu dışı konum kullanılmaz', async () => {
  for (const sayfa of [harita('BAŞKA'), harita('ÖRNEK', 0, 0), 'boş']) {
    const o = ortam([FORM, tablo(satir()), sayfa]);
    const { eczaneler } = await cekIl(BAYBURT, o);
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
    await assert.rejects(cekIl(BAYBURT, o), EngelHatasi);
    assert.equal(o.cagri.length, 1);
  }
});

test('çekme: geçici hatada 10 saniye sonra bir tekrar, kalıcı hata engel sayılmaz', async () => {
  const o = ortam([[500], FORM, tablo(satir()), harita('ÖRNEK')]);
  assert.equal((await cekIl(BAYBURT, o)).eczaneler.length, 1);
  assert.equal(o.beklemeler[0], 10_000);
  await assert.rejects(cekIl(BAYBURT, ortam([[500], [500]])), (h) => !(h instanceof EngelHatasi));
});

test('çekme: başka siteye yönlendirme izlenmez', async () => {
  const disari = [302, '', { location: 'https://example.com/' }];
  await assert.rejects(cekIl(BAYBURT, ortam([disari, disari])), /HTTP 302/);
});

test('çekme: bitmeyen kuyruk bırakılır', async () => {
  const o = ortam([...Array(2)].flatMap(() => [FORM, KUYRUK, ...Array(15).fill('{"requestStatus":"RESUMING"}')]));
  await assert.rejects(cekIl(BAYBURT, o), /kuyruğu bitmedi/);
});

const izmir = (ek = {}) => izmirOku(JSON.stringify([{
  Tarih: '2027-01-01T08:00:00', LokasyonY: '27.15', LokasyonX: '38.42', BolgeAciklama: '', Adi: 'ÖRNEK ECZANESİ',
  Telefon: '02320000000', Adres: 'DENEME MAH. IRMAK CAD. NO:1/C', Bolge: 'BUCA 1', ...ek,
}]));

test('İzmir: kayıt çevrilir', () => {
  assert.deepEqual(izmir(), {
    eczaneler: [{
      il: 'izmir', ilce: 'Buca', ad: 'Örnek Eczanesi', adres: 'Deneme Mah. Irmak Cad. No:1/C', tel: '+902320000000',
      enlem: 38.42, boylam: 27.15, baslangic: '2027-01-01T09:00:00+03:00', bitis: '2027-01-02T09:00:00+03:00',
    }],
    atilan: 0, telsiz: 0, yarin: [],
  });
  assert.equal(izmir({ Tarih: null }).atilan, 1);
  assert.throws(() => izmirOku('{"hata":1}'), /değişmiş/);
});

test('İzmir: açıklamadaki saat nöbetin bitişidir', () => {
  const bitis = (BolgeAciklama) => izmir({ BolgeAciklama }).eczaneler[0].bitis.slice(0, 16);
  assert.equal(bitis('24:00DEN SONRA- ÇAMDİBİ'), '2027-01-02T00:00');
  assert.equal(bitis("01:00'DEN SONRA- ŞİRİNYER "), '2027-01-02T01:00');
  assert.equal(bitis('24:00A KADAR'), '2027-01-02T00:00');
  assert.equal(bitis('19:00 DAN SONRA- İCAP NÖBETİ TUTULMAKTADIR.'), '2027-01-01T19:00');
});

test('İzmir: bölgeden ilçe', () => {
  assert.deepEqual(
    ['BORNOVA 3', ' ATATÜRK OSMANGAZİ', 'ESKİ FOÇA', 'SEFERİHİSAR-SIĞACIK BÖLGESİ', 'URLA 2 ', 'KINIK', 'YENİ BÖLGE'].map(ilcesi),
    ['Bornova', 'Bornova', 'Foça', 'Seferihisar', 'Urla', 'Kınık', 'Yeni Bölge'],
  );
});

test('metin: Türkçe büyük harf, ad ve telefon', () => {
  assert.equal(basHarf('IŞIK İNCİ'), 'Işık İnci');
  assert.equal(basHarf('Dr.Ülkü NO:1'), 'Dr.Ülkü NO:1');
  assert.equal(eczaneAdi('A &amp; B'), 'A & B Eczanesi');
  assert.equal(eczaneAdi('PINAR ECZANESİ'), 'Pınar Eczanesi');
  assert.equal(eczaneAdi(' '), '');
  assert.deepEqual(['0 - (553) 000 - 0000', '905530000000', '0232 000', null].map(telefon), ['+905530000000', '+905530000000', null, null]);
});
