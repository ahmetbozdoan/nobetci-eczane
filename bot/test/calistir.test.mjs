import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { cekIl, EngelHatasi } from '../cek.mjs';
import { calistir, eksikIller, apiUret, durumOku } from '../calistir.mjs';
import { sorunlar } from '../saglik.mjs';

const T = (s) => new Date(`${s}+03:00`);
const AKSAM = T('2026-12-29T17:30:00');
const IL = (kod, kaynak = 'var') => ({ kod, ad: kod.toUpperCase(), kaynak });
const UC = [IL('a'), IL('b'), IL('c')];
const ecz = (ek = {}) => ({
  il: 'b', ilce: 'x', ad: 'Eski', adres: 'x', tel: '+90', enlem: 38, boylam: 32,
  baslangic: '2026-12-29T19:00:00+03:00', bitis: '2026-12-30T08:30:00+03:00', ...ek,
});
const ilDurumu = (ek = {}) => ({ guncellendi: null, sayilar: [], ustUsteRet: 0, sonRet: null, azSayi: null, eczaneler: [], ...ek });
const html = (n = 1) => Array.from({ length: n }, (_, i) => `<script type="application/ld+json">${JSON.stringify({
  '@type': 'Pharmacy', name: `E${i}`, telephone: '+90', address: { addressLocality: 'x', streetAddress: 'y' },
  openingHoursSpecification: { validFrom: '2026-12-29T19:00:00+03:00', validThrough: '2026-12-30T08:30:00+03:00' },
})}</script>`).join('');

function sahteFetch(...yanitlar) {
  const cagri = [];
  const fetch = async (url, ayar) => {
    cagri.push({ url, ayar });
    const [status, govde] = yanitlar[cagri.length - 1];
    return new Response(govde, { status });
  };
  return { fetch, cagri };
}
const cek = async (yanitlar) => {
  const s = sahteFetch(...yanitlar);
  const beklemeler = [];
  const sonuc = await cekIl('konya', { fetch: s.fetch, bekle: async (ms) => beklemeler.push(ms) }).catch((e) => e);
  return { sonuc, cagri: s.cagri, beklemeler };
};

test('çekme: doğru adres ve bot adı', async () => {
  const { sonuc, cagri } = await cek([[200, 'sayfa']]);
  assert.equal(sonuc, 'sayfa');
  assert.equal(cagri[0].url, 'https://nobetcieczane.org/konya');
  assert.equal(cagri[0].ayar.headers['User-Agent'], 'NobetciEczaneBot/1.0');
});

test('çekme: 403, 429 ve bot doğrulaması engeldir, tekrar denenmez', async () => {
  const dogrulama = '<script src="https://challenges.cloudflare.com/x"></script>';
  for (const yanit of [[403, ''], [429, ''], [200, dogrulama], [503, dogrulama]]) {
    const { sonuc, cagri } = await cek([yanit]);
    assert.ok(sonuc instanceof EngelHatasi, String(yanit[0]));
    assert.equal(cagri.length, 1);
  }
});

test('çekme: geçici hatada 10 saniye sonra bir tekrar', async () => {
  const { sonuc, beklemeler } = await cek([[500, ''], [200, 'sayfa']]);
  assert.equal(sonuc, 'sayfa');
  assert.deepEqual(beklemeler, [10000]);
});

test('çekme: kalıcı hata ve yönlendirme engel sayılmaz', async () => {
  for (const kod of [500, 301]) {
    const { sonuc, cagri } = await cek([[kod, ''], [kod, '']]);
    assert.ok(sonuc instanceof Error && !(sonuc instanceof EngelHatasi));
    assert.equal(cagri.length, 2);
  }
});

const kos = async ({ durum = { iller: {} }, iller = UC, yanit = {}, mod = 'tam', simdi = AKSAM } = {}) => {
  const istenen = [];
  const beklemeler = [];
  const s = await calistir({
    mod, durum, iller, simdi: () => simdi,
    bekle: async (ms) => beklemeler.push(ms),
    cek: async (kod) => {
      istenen.push(kod);
      if (yanit[kod] instanceof Error) throw yanit[kod];
      return yanit[kod] ?? html();
    },
  });
  return { ...s, istenen, beklemeler };
};

test('akış: hepsi iyi', async () => {
  const { durum, ozet, beklemeler } = await kos();
  assert.deepEqual(ozet, { denenen: 3, kabul: ['a', 'b', 'c'], ret: [], engellendi: false, sureDoldu: false });
  assert.deepEqual(beklemeler, [3000, 3000]);
  assert.deepEqual(durum.iller.a.sayilar, [1]);
  assert.equal(durum.iller.a.guncellendi, '2026-12-29T17:30:00+03:00');
});

test('akış: engelde toplananlar korunur, kalanlar istenmez', async () => {
  const { durum, ozet, istenen } = await kos({ yanit: { b: new EngelHatasi('403') } });
  assert.deepEqual(istenen, ['a', 'b']);
  assert.equal(ozet.engellendi, true);
  assert.equal(durum.iller.a.eczaneler.length, 1);
});

test('akış: ağ hatası yalnız o ili etkiler, eski kayıtlar durur', async () => {
  const { durum, ozet } = await kos({
    durum: { iller: { b: ilDurumu({ eczaneler: [ecz()] }) } }, yanit: { b: new Error('500') },
  });
  assert.deepEqual(ozet.kabul, ['a', 'c']);
  assert.deepEqual(ozet.ret, [{ kod: 'b', neden: 'ag' }]);
  assert.equal(durum.iller.b.eczaneler[0].ad, 'Eski');
  assert.equal(durum.iller.b.ustUsteRet, 1);
});

test('akış: ret sayılır, sonraki kabul sıfırlar', async () => {
  const ilk = await kos({ yanit: { b: '<html></html>' } });
  assert.equal(ilk.durum.iller.b.ustUsteRet, 1);
  assert.deepEqual(ilk.durum.iller.b.sonRet, { neden: 'bos', sayi: 0 });
  const son = await kos({ durum: ilk.durum });
  assert.equal(son.durum.iller.b.ustUsteRet, 0);
  assert.equal(son.durum.iller.b.sonRet, null);
});

test('akış: düşük sayı hafızası ağ hatasını atlatır, kabulde silinir', async () => {
  const b = ilDurumu({ sayilar: [10, 10, 10], eczaneler: [ecz()] });
  const bir = await kos({ durum: { iller: { b } }, yanit: { b: html(4) } });
  assert.equal(bir.durum.iller.b.azSayi, 4);
  const iki = await kos({ durum: bir.durum, yanit: { b: new Error('500') } });
  assert.equal(iki.durum.iller.b.azSayi, 4);
  const uc = await kos({ durum: iki.durum, yanit: { b: html(4) } });
  assert.ok(uc.ozet.kabul.includes('b'));
  assert.equal(uc.durum.iller.b.azSayi, null);
});

test('akış: 12 dakikada durur, toplananlar korunur', async () => {
  let an = AKSAM.getTime();
  const { durum, ozet } = await calistir({
    mod: 'tam', durum: { iller: {} }, iller: UC, bekle: async () => {}, simdi: () => new Date(an),
    cek: async () => { an += 7 * 60_000; return html(); },
  });
  assert.deepEqual(ozet, { denenen: 2, kabul: ['a', 'b'], ret: [], engellendi: false, sureDoldu: true });
  assert.equal(durum.iller.b.eczaneler.length, 1);
});

test('akış: en çok 7 sayı tutulur', async () => {
  const { durum } = await kos({ durum: { iller: { a: ilDurumu({ sayilar: [9, 1, 1, 1, 1, 1, 1] }) } }, yanit: { a: html(2) } });
  assert.deepEqual(durum.iller.a.sayilar, [1, 1, 1, 1, 1, 1, 2]);
});

test('akış: kaynağı kapalı il istenmez', async () => {
  const { istenen } = await kos({ iller: [IL('a'), IL('b', 'yok')] });
  assert.deepEqual(istenen, ['a']);
});

test('eksik iller', () => {
  const bugun = [ecz()];
  const dun = [ecz({ baslangic: '2026-12-28T19:00:00+03:00', bitis: '2026-12-29T19:00:00+03:00' })];
  const eksikMi = (saat, guncellendi, eczaneler) => eksikIller(
    { iller: { b: ilDurumu({ guncellendi, eczaneler }) } }, [IL('b')], T(`2026-12-29T${saat}:00`)).length === 1;
  assert.equal(eksikMi('10:15', '2026-12-29T09:16:00+03:00', bugun), false);
  assert.equal(eksikMi('10:15', '2026-12-28T17:31:00+03:00', bugun), true);
  assert.equal(eksikMi('10:15', '2026-12-29T09:16:00+03:00', dun), true);
  assert.equal(eksikMi('19:30', '2026-12-29T09:16:00+03:00', bugun), true);
  assert.equal(eksikMi('19:30', '2026-12-29T17:31:00+03:00', bugun), false);
  assert.deepEqual(eksikIller({ iller: {} }, UC, AKSAM), ['a', 'b', 'c']);
  // Gece: kaynak 09:00'dan önce yenilenmez, dün alınan liste hâlâ geçerlidir. Geciken çalışma siteyi yeniden taramaz.
  assert.equal(eksikMi('00:15', '2026-12-28T14:20:00+03:00', dun), false);
  assert.equal(eksikMi('08:59', '2026-12-28T17:43:00+03:00', dun), false);
  assert.equal(eksikMi('09:00', '2026-12-28T17:43:00+03:00', dun), true);
  assert.equal(eksikMi('00:15', '2026-12-28T08:30:00+03:00', dun), true);
});

test('eksik modu yalnız eksik illeri ister', async () => {
  const { istenen } = await kos({
    mod: 'eksik', simdi: T('2026-12-29T19:30:00'),
    durum: { iller: { a: ilDurumu({ guncellendi: '2026-12-29T17:31:00+03:00', eczaneler: [ecz({ il: 'a' })] }) } },
  });
  assert.deepEqual(istenen, ['b', 'c']);
});

test('API çıktısı', () => {
  const biten = ecz({ ad: 'Biten', bitis: '2026-12-29T17:30:00+03:00' });
  const api = apiUret({ iller: { b: ilDurumu({ guncellendi: '2026-12-29T17:29:00+03:00', eczaneler: [ecz(), biten] }) } },
    [IL('a', 'yok'), IL('b'), IL('c')], AKSAM);
  assert.deepEqual(api, {
    olusturuldu: '2026-12-29T17:30:00+03:00',
    yolServisi: 'https://routing.openstreetmap.de/routed-car',
    iller: [
      { kod: 'a', ad: 'A', durum: 'yok', guncellendi: null },
      { kod: 'b', ad: 'B', durum: 'var', guncellendi: '2026-12-29T17:29:00+03:00' },
      { kod: 'c', ad: 'C', durum: 'var', guncellendi: null },
    ],
    eczaneler: [ecz()],
  });
});

test('kapatılan ilin eski kayıtları yayımlanmaz', () => {
  assert.deepEqual(apiUret({ iller: { b: ilDurumu({ eczaneler: [ecz()] }) } }, [IL('b', 'yok')], AKSAM).eczaneler, []);
});

test('sağlık: engel, üst üste ret ve toplu başarısızlık bildirilir', () => {
  const ozet = { denenen: 3, kabul: ['a'], ret: [], engellendi: false };
  const durum = (n) => ({ iller: { b: ilDurumu({ ustUsteRet: n, sonRet: { neden: 'bos', sayi: 0 } }) } });
  assert.deepEqual(sorunlar(durum(1), ozet), []);
  assert.match(sorunlar(durum(2), ozet).join(), /\bb\b/);
  assert.equal(sorunlar(durum(0), { ...ozet, engellendi: true }).length, 1);
  assert.equal(sorunlar(durum(0), { ...ozet, sureDoldu: true }).length, 1);
  assert.equal(sorunlar(durum(0), { ...ozet, kabul: [] }).length, 1);
  assert.deepEqual(sorunlar(durum(0), { denenen: 0, kabul: [], ret: [], engellendi: false }), []);
});

test('durum dosyası: yoksa boş başlar, bozuksa hata verir', () => {
  const klasor = fs.mkdtempSync(path.join(os.tmpdir(), 'nobet-'));
  try {
    assert.deepEqual(durumOku(klasor), { iller: {} });
    fs.writeFileSync(path.join(klasor, 'durum.json'), '{bozuk');
    assert.throws(() => durumOku(klasor), SyntaxError);
  } finally {
    fs.rmSync(klasor, { recursive: true });
  }
});
