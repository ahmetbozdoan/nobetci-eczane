import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { calistir, eksikIller, apiUret, durumOku } from '../calistir.mjs';
import { ILLER } from '../iller.mjs';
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
const liste = (n = 1, ek = {}) => ({
  eczaneler: Array.from({ length: n }, (_, i) => ecz({ ad: `E${i}` })), atilan: 0, yarin: [], ...ek,
});

const kos = async ({ durum = { iller: {} }, iller = UC, yanit = {}, engel = {}, mod = 'tam', simdi = AKSAM } = {}) => {
  const istenen = [];
  const beklemeler = [];
  const ortam = [];
  const s = await calistir({
    mod, durum, iller, simdi: () => simdi,
    bekle: async (ms) => beklemeler.push(ms),
    cek: async ({ kod }, ek) => {
      istenen.push(kod);
      ortam.push(ek);
      for (const ad of engel[kod] ?? []) ek.engelli.add(ad);
      if (yanit[kod] instanceof Error) throw yanit[kod];
      return yanit[kod] ?? liste();
    },
  });
  return { ...s, istenen, beklemeler, ortam };
};

test('akış: hepsi iyi', async () => {
  const { durum, ozet, beklemeler } = await kos();
  assert.deepEqual(ozet, { denenen: 3, kabul: ['a', 'b', 'c'], ret: [], engellendi: false, sureDoldu: false });
  assert.deepEqual(beklemeler, [3000, 3000]);
  assert.deepEqual(durum.iller.a.sayilar, [1]);
  assert.equal(durum.iller.a.guncellendi, '2026-12-29T17:30:00+03:00');
});

test('akış: bütün kaynaklar engellerse toplananlar korunur, kalanlar istenmez', async () => {
  const { durum, ozet, istenen } = await kos({ engel: { b: ['enabiz', 'edevlet', 'yedek'] }, yanit: { b: new Error('yanıt yok') } });
  assert.deepEqual(istenen, ['a', 'b']);
  assert.equal(ozet.engellendi, true);
  assert.equal(durum.iller.a.eczaneler.length, 1);
});

test('akış: bir kaynak engellerse öbürüyle sürer ama bildirilir', async () => {
  const { ozet, istenen } = await kos({ engel: { a: ['enabiz'] } });
  assert.deepEqual(istenen, ['a', 'b', 'c']);
  assert.deepEqual([ozet.engellendi, ozet.kabul.length], [true, 3]);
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
  const ilk = await kos({ yanit: { b: liste(0) } });
  assert.equal(ilk.durum.iller.b.ustUsteRet, 1);
  assert.deepEqual(ilk.durum.iller.b.sonRet, { neden: 'bos', sayi: 0 });
  const son = await kos({ durum: ilk.durum });
  assert.equal(son.durum.iller.b.ustUsteRet, 0);
  assert.equal(son.durum.iller.b.sonRet, null);
});

test('akış: düşük sayı hafızası ağ hatasını atlatır, kabulde silinir', async () => {
  const b = ilDurumu({ sayilar: [10, 10, 10], eczaneler: [ecz()] });
  const bir = await kos({ durum: { iller: { b } }, yanit: { b: liste(4) } });
  assert.equal(bir.durum.iller.b.azSayi, 4);
  const iki = await kos({ durum: bir.durum, yanit: { b: new Error('500') } });
  assert.equal(iki.durum.iller.b.azSayi, 4);
  const uc = await kos({ durum: iki.durum, yanit: { b: liste(4) } });
  assert.ok(uc.ozet.kabul.includes('b'));
  assert.equal(uc.durum.iller.b.azSayi, null);
});

test('akış: 50 dakikada durur, toplananlar korunur', async () => {
  let an = AKSAM.getTime();
  const { durum, ozet } = await calistir({
    mod: 'tam', durum: { iller: {} }, iller: UC, bekle: async () => {}, simdi: () => new Date(an),
    cek: async () => { an += 26 * 60_000; return liste(); },
  });
  assert.deepEqual(ozet, { denenen: 2, kabul: ['a', 'b'], ret: [], engellendi: false, sureDoldu: true });
  assert.equal(durum.iller.b.eczaneler.length, 1);
});

test('akış: en çok 7 sayı tutulur', async () => {
  const { durum } = await kos({ durum: { iller: { a: ilDurumu({ sayilar: [9, 1, 1, 1, 1, 1, 1] }) } }, yanit: { a: liste(2) } });
  assert.deepEqual(durum.iller.a.sayilar, [1, 1, 1, 1, 1, 1, 2]);
});

test('akış: kaynağı kapalı il istenmez', async () => {
  const { istenen } = await kos({ iller: [IL('a'), IL('b', 'yok')] });
  assert.deepEqual(istenen, ['a']);
});

test('akış: yarının listesi yalnız akşam istenir ve bugünkünün yanına eklenir', async () => {
  const sabah = await kos({ iller: [IL('b')], simdi: T('2026-12-29T09:12:00') });
  assert.equal(sabah.ortam[0].yarin, false);
  const yarinki = ecz({ ad: 'Yarın', baslangic: '2026-12-30T19:00:00+03:00', bitis: '2026-12-31T08:30:00+03:00' });
  const aksam = await kos({ iller: [IL('b')], yanit: { b: liste(1, { yarin: [yarinki] }) } });
  assert.equal(aksam.ortam[0].yarin, true);
  assert.deepEqual(aksam.durum.iller.b.eczaneler.map((e) => e.ad), ['E0', 'Yarın']);
  assert.deepEqual(aksam.durum.iller.b.sayilar, [1]);
});

test('akış: bulunan konumlar sonraki çalışmaya kalır', async () => {
  const { durum } = await calistir({
    mod: 'tam', durum: { iller: {}, konumlar: { eski: [38, 32] } }, iller: [IL('a')], bekle: async () => {}, simdi: () => AKSAM,
    cek: async (_il, { konumlar }) => { konumlar.yeni = [39, 33]; return liste(); },
  });
  assert.deepEqual(durum.konumlar, { eski: [38, 32], yeni: [39, 33] });
});

test('akış: kapatılan ilin kaydı silinir, sağlık uyarısı vermez', async () => {
  const b = ilDurumu({ ustUsteRet: 5, sonRet: { neden: 'bos', sayi: 0 } });
  const { durum, ozet } = await kos({ iller: [IL('a'), IL('b', 'yok')], durum: { iller: { b } } });
  assert.deepEqual(Object.keys(durum.iller), ['a']);
  assert.deepEqual(sorunlar(durum, ozet), []);
});

test('il tablosu: plakalar ve kaynaklar', () => {
  const il = (kod) => ILLER.find((i) => i.kod === kod);
  assert.equal(ILLER.length, 82);
  assert.deepEqual(['adana', 'ankara', 'istanbul', 'mersin', 'zonguldak', 'duzce'].map((k) => il(k).plaka), [1, 6, 34, 33, 67, 81]);
  assert.equal(new Set(ILLER.map((i) => i.plaka)).size, 82);
  const say = (k) => ILLER.filter((i) => i.kaynak === k).length;
  assert.deepEqual([say('edevlet'), say('enabiz'), say('yedek')], [54, 20, 8]);
  assert.deepEqual(['ankara', 'istanbul', 'van', 'kktc'].map((k) => il(k).kaynak), ['edevlet', 'enabiz', 'yedek', 'yedek']);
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

const IKI_ILCE = [ecz({ ilce: 'x', ad: 'E1' }), ecz({ ilce: 'y', ad: 'E2' })];
const DORT_ILCELI = [{ ...IL('b'), ilceSayisi: 4 }];

test('akış: kayıtta kalmış eksik ilçeli liste yayımlanmaz ve il yeniden istenir', async () => {
  const b = ilDurumu({ guncellendi: '2026-12-29T17:20:00+03:00', sayilar: [1], eczaneler: [ecz()] });
  const { durum, ozet, istenen } = await kos({ iller: DORT_ILCELI, mod: 'eksik', durum: { iller: { b } }, yanit: { b: liste(1) } });
  assert.deepEqual(istenen, ['b']);
  assert.deepEqual(ozet.ret, [{ kod: 'b', neden: 'ilce' }]);
  assert.deepEqual(apiUret(durum, DORT_ILCELI, AKSAM).eczaneler, []);
});

test('akış: tam liste eksik ilçeli yeni liste yüzünden silinmez', async () => {
  const b = ilDurumu({ eczaneler: IKI_ILCE });
  const { durum } = await kos({ iller: DORT_ILCELI, durum: { iller: { b } }, yanit: { b: liste(1) } });
  assert.equal(durum.iller.b.eczaneler.length, 2);
});

test('akış: yarının listesi eksik ilçeliyse yalnız bugün saklanır', async () => {
  const yarinki = { baslangic: '2026-12-30T19:00:00+03:00', bitis: '2026-12-31T08:30:00+03:00' };
  const sakla = async (yarin) => (await kos({ iller: DORT_ILCELI, yanit: { b: { eczaneler: IKI_ILCE, atilan: 0, yarin } } })).durum.iller.b.eczaneler.length;
  assert.equal(await sakla([ecz(yarinki)]), 2);
  assert.equal(await sakla(IKI_ILCE.map((e) => ({ ...e, ...yarinki }))), 4);
});

test('listesi olan her ilin nöbet tutulan ilçe sayısı bellidir', () => {
  const acik = ILLER.filter((i) => i.kaynak !== 'yok');
  assert.deepEqual(acik.filter((i) => !(i.ilceSayisi > 0)).map((i) => i.kod), []);
  assert.equal(ILLER.find((i) => i.kod === 'istanbul').ilceSayisi, 39);
});
