import { test } from 'node:test';
import assert from 'node:assert/strict';
import { denetle, birlestir, nobetGunu } from '../denetle.mjs';

const AKSAM = new Date('2026-12-29T17:30:00+03:00');
const SABAH = new Date('2026-12-30T09:15:00+03:00');
const ecz = (ek = {}) => ({
  il: 'konya', ilce: 'Meram', ad: 'Deneme', adres: 'x', tel: '+903320000000', enlem: 37.8, boylam: 32.4,
  baslangic: '2026-12-29T19:00:00+03:00', bitis: '2026-12-30T08:30:00+03:00', ...ek,
});
const sonuc = (n, { telsiz = 0, atilan = 0, ek = {} } = {}) => ({
  eczaneler: Array.from({ length: n }, (_, i) => ecz({ ad: `E${i}`, ...ek, ...(i < telsiz ? { tel: null } : {}) })),
  telsiz, atilan,
});
const once = (azSayi = null, eczaneler = [ecz()]) => ({
  guncellendi: null, sayilar: [10, 10, 10], ustUsteRet: 0, sonRet: null, azSayi, eczaneler,
});
const KABUL = { kabul: true, neden: null };
const ret = (neden) => ({ kabul: false, neden });

test('kayıt yoksa bos', () => assert.deepEqual(denetle(sonuc(0), undefined, AKSAM), ret('bos')));

test('bütün nöbetler bitmişse gecmis', () => {
  const s = sonuc(3, { ek: { baslangic: '2026-12-28T19:00:00+03:00', bitis: '2026-12-29T08:30:00+03:00' } });
  assert.deepEqual(denetle(s, undefined, AKSAM), ret('gecmis'));
});

test('gündüz, henüz başlamamış nöbet kabul edilir', () => {
  assert.deepEqual(denetle(sonuc(3), undefined, new Date('2026-12-29T11:00:00+03:00')), KABUL);
});

test('KKTC bitişi metin değil an olarak karşılaştırılır', () => {
  const s = sonuc(2, { ek: { baslangic: '2026-12-29T08:00:00+02:00', bitis: '2026-12-30T00:00:00+02:00' } });
  assert.deepEqual(denetle(s, undefined, new Date('2026-12-30T00:30:00+03:00')), KABUL);
  assert.deepEqual(denetle(s, undefined, new Date('2026-12-30T01:00:00+03:00')), ret('gecmis'));
});

test('ortancanın yarısından az kayıt reddedilir, yarısı kabul edilir', () => {
  assert.deepEqual(denetle(sonuc(4), once(), AKSAM), ret('az'));
  assert.deepEqual(denetle(sonuc(5), once(), AKSAM), KABUL);
});

test('aynı düşük sayı ikinci kez gelirse kabul edilir', () => {
  assert.deepEqual(denetle(sonuc(4), once(4), AKSAM), KABUL);
  assert.deepEqual(denetle(sonuc(2), once(4), AKSAM), ret('az'));
});

test('ikinci düşük sayı yakınsa ya da eski nöbet kalmadıysa kabul edilir', () => {
  assert.deepEqual(denetle(sonuc(3), once(4), AKSAM), KABUL);
  const bitmis = [ecz({ baslangic: '2026-12-28T19:00:00+03:00', bitis: '2026-12-29T08:30:00+03:00' })];
  assert.deepEqual(denetle(sonuc(1), once(4, bitmis), AKSAM), KABUL);
  assert.deepEqual(denetle(sonuc(1), once(null, bitmis), AKSAM), ret('az'));
});

test('iki eczaneli ilde bir telefonsuz kayıt ili düşürmez', () => {
  assert.deepEqual(denetle(sonuc(2, { telsiz: 1 }), undefined, AKSAM), KABUL);
});

test('atılan kayıt %10 üstündeyse reddedilir', () => {
  assert.deepEqual(denetle(sonuc(18, { atilan: 3 }), undefined, AKSAM), ret('eksik'));
  assert.deepEqual(denetle(sonuc(18, { atilan: 2 }), undefined, AKSAM), KABUL);
});

test('telefon eksikliği ili ancak çoğunluktaysa düşürür (Gaziantep: 22 kayıtta 6)', () => {
  assert.deepEqual(denetle(sonuc(22, { telsiz: 6 }), undefined, AKSAM), KABUL);
  assert.deepEqual(denetle(sonuc(22, { telsiz: 12 }), undefined, AKSAM), ret('eksik'));
  assert.deepEqual(denetle(sonuc(2, { telsiz: 2 }), undefined, AKSAM), KABUL);
});

test('geçmişi olmayan ilde tek kayıt kabul edilir', () => {
  assert.deepEqual(denetle(sonuc(1), undefined, AKSAM), KABUL);
});

test('birleştirme: süren eski nöbet kalır, biten düşer', () => {
  const suren = ecz({ ad: 'Süren', bitis: '2026-12-30T19:00:00+03:00' });
  const biten = ecz({ ad: 'Biten' });
  const yeni = [ecz({ ad: 'Yeni', baslangic: '2026-12-30T19:00:00+03:00', bitis: '2026-12-31T08:30:00+03:00' })];
  assert.deepEqual(birlestir([suren, biten], yeni, SABAH).map((e) => e.ad), ['Süren', 'Yeni']);
});

test('birleştirme: aynı günde kaynağın çıkardığı eczane düşer', () => {
  const gun30 = { baslangic: '2026-12-30T19:00:00+03:00', bitis: '2026-12-31T08:30:00+03:00' };
  assert.deepEqual(birlestir([ecz({ ad: 'Çıkan', ...gun30 })], [ecz({ ad: 'Yeni', ...gun30 })], SABAH).map((e) => e.ad), ['Yeni']);
});

test('nöbet günü başlangıç tarihidir', () => assert.equal(nobetGunu(ecz()), '2026-12-29'));

test('gününü yazmayan kaynak dünün listesini veriyorsa bayat', () => {
  const bugun = { baslangic: '2026-12-30T18:00:00+03:00', bitis: '2026-12-31T08:30:00+03:00' };
  const dun = once(null, [ecz({ ad: 'E0' }), ecz({ ad: 'E1' })]);
  const yeni = (n, tarihsiz) => ({ ...sonuc(n, { ek: bugun }), tarihsiz });
  const dene = (s, o) => denetle(s, { ...o, sayilar: [] }, SABAH);
  // sonuc() adı ek'ten önce yazar; kayıtlar E0, E1, E2 adını alır.
  assert.deepEqual(dene(yeni(2, true), dun), ret('bayat'));
  assert.deepEqual(dene(yeni(3, true), dun), KABUL);
  assert.deepEqual(dene(yeni(2, false), dun), KABUL);
  assert.deepEqual(dene(yeni(2, true), once(null, [])), KABUL);
  // Aynı gün yeniden sorulunca liste elbette aynıdır.
  assert.deepEqual(dene(yeni(2, true), once(null, [ecz({ ad: 'E0', ...bugun }), ecz({ ad: 'E1', ...bugun })])), KABUL);
});
