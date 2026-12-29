import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { ILLER } from '../iller.mjs';
import { ayikla } from '../ayikla.mjs';

const oku = (ad) => fs.readFileSync(new URL(`./ornek/${ad}.html`, import.meta.url), 'utf8');
const sayfa = (...bloklar) => bloklar
  .map((b) => `<script type="application/ld+json">${typeof b === 'string' ? b : JSON.stringify(b)}</script>`)
  .join('\n');
const kayit = (ek = {}) => ({
  '@type': 'Pharmacy', name: 'Deneme Eczanesi', telephone: '+903320000000',
  address: { '@type': 'PostalAddress', streetAddress: 'Bir Sk. 1', addressLocality: 'Meram', addressRegion: 'Konya' },
  geo: { latitude: 37.8, longitude: 32.4 },
  openingHoursSpecification: { validFrom: '2026-12-29T18:00:00+03:00', validThrough: '2026-12-30T08:30:00+03:00' },
  ...ek,
});

test('82 sayfa, kodlar tekil', () => {
  assert.equal(ILLER.length, 82);
  assert.equal(new Set(ILLER.map((i) => i.kod)).size, 82);
  assert.equal(ILLER.find((i) => i.kod === 'istanbul').ad, 'İstanbul');
  assert.equal(ILLER.find((i) => i.kod === 'kktc').ad, 'KKTC');
  assert.ok(ILLER.every((i) => i.kaynak === 'var' && /^[a-z]+$/.test(i.kod)));
});

test('Konya: 32 kayıt, 21 ilçe, alanlar dolu', () => {
  const { eczaneler, atilan } = ayikla(oku('konya'), 'konya');
  assert.equal(eczaneler.length, 32);
  assert.equal(atilan, 0);
  assert.equal(new Set(eczaneler.map((e) => e.ilce)).size, 21);
  assert.deepEqual(eczaneler.find((e) => e.ad === 'İşcan Eczanesi'), {
    il: 'konya', ilce: 'Akşehir', ad: 'İşcan Eczanesi',
    adres: 'Kileci Mah. Dr. Vahdi Yamalık Cad. No:8A', tel: '+903325027758',
    enlem: 38.35333, boylam: 31.420528,
    baslangic: '2026-12-29T18:00:00+03:00', bitis: '2026-12-30T08:30:00+03:00',
  });
});

test('KKTC: konum null, saat dilimi korunur', () => {
  const { eczaneler } = ayikla(oku('kktc'), 'kktc');
  assert.equal(eczaneler.length, 13);
  assert.ok(eczaneler.every((e) => e.enlem === null && e.boylam === null && e.bitis.endsWith('+02:00')));
});

test('Ankara: telefonsuz kayıt tel null olur', () => {
  const s = ayikla(oku('ankara'), 'ankara');
  assert.equal(s.eczaneler.length, 47);
  assert.equal(s.telsiz, 1);
  assert.equal(s.eczaneler.filter((e) => e.tel === null).length, 1);
});

test('bozuk JSON bloğu diğer blokları engellemez', () => {
  assert.equal(ayikla(sayfa('{bozuk', kayit()), 'konya').eczaneler.length, 1);
});

test('HTML kaçışları çözülür', () => {
  const { eczaneler } = ayikla(sayfa(kayit({ name: 'A &amp; B Eczanesi' })), 'konya');
  assert.equal(eczaneler[0].ad, 'A & B Eczanesi');
});

test('adı ya da bitişi olmayan kayıt atılır', () => {
  assert.deepEqual(ayikla(sayfa(kayit({ name: ' ' })), 'konya'), { eczaneler: [], atilan: 1, telsiz: 0 });
  const saatsiz = kayit({ openingHoursSpecification: { validFrom: '2026-12-29T18:00:00+03:00' } });
  assert.equal(ayikla(sayfa(saatsiz), 'konya').atilan, 1);
});

test('0,0 konumu null olur, kayıt kalır', () => {
  const { eczaneler } = ayikla(sayfa(kayit({ geo: { latitude: 0, longitude: 0 } })), 'konya');
  assert.equal(eczaneler[0].enlem, null);
  assert.equal(eczaneler[0].boylam, null);
});

test('ld+json yoksa boş sonuç', () => {
  assert.deepEqual(ayikla('<html></html>', 'konya'), { eczaneler: [], atilan: 0, telsiz: 0 });
});

test('süresi imkânsız nöbet atılır, 24 saatlik kalır', () => {
  const nobet = (validThrough) => ayikla(sayfa(kayit({
    openingHoursSpecification: { validFrom: '2026-12-29T18:00:00+03:00', validThrough },
  })), 'konya');
  assert.equal(nobet('2027-12-30T08:30:00+03:00').atilan, 1);
  assert.equal(nobet('2026-12-29T18:00:00+03:00').atilan, 1);
  assert.equal(nobet('2026-12-29T08:30:00+03:00').atilan, 1);
  assert.equal(nobet('2026-12-30T18:00:00+03:00').eczaneler.length, 1);
});

test('başka ilin kaydı atılır, yazım farkı ve boş il kabul edilir', () => {
  const bolge = (addressRegion, kod) => ayikla(sayfa(kayit({ address: { addressLocality: 'x', addressRegion } })), kod);
  assert.deepEqual(bolge('İstanbul', 'konya'), { eczaneler: [], atilan: 1, telsiz: 0 });
  assert.equal(bolge('Hakkâri', 'hakkari').eczaneler.length, 1);
  assert.equal(bolge('ŞANLIURFA', 'sanliurfa').eczaneler.length, 1);
  assert.equal(bolge('Iğdır', 'igdir').eczaneler.length, 1);
  assert.equal(bolge(undefined, 'konya').eczaneler.length, 1);
});

test('adresteki ham satır sonu bütün ili düşürmez', () => {
  const ham = JSON.stringify(kayit()).replace('Bir Sk. 1', 'Bir Sk.\n1');
  assert.equal(ayikla(sayfa(ham), 'konya').eczaneler[0].adres, 'Bir Sk. 1');
});

test('ilçesi boş kayıt Merkez sayılır', () => {
  const { eczaneler } = ayikla(sayfa(kayit({ address: { addressLocality: '', addressRegion: 'Yalova' } })), 'yalova');
  assert.equal(eczaneler[0].ilce, 'Merkez');
});
