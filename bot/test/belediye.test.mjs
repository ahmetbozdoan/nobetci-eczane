import { test } from 'node:test';
import assert from 'node:assert/strict';
import { denizliOku, kayseriOku, nobetGunuSimdi, trabzonOku } from '../belediye.mjs';
import { cekIl } from '../cek.mjs';

// Örnek kayıtlar uydurmadır; biçim kaynaktaki gibidir.
const GUN = '2027-01-01';
const kart = (ek = {}) => {
  const e = { ad: '&#xD6;RNEK', ilce: 'AK&#xC7;AABAT', tel: '0462 000 00 00', bas: '2027-01-01 08:00:00', bit: '2027-01-02 08:00:00', ...ek };
  return `<div class="eczane-card card" data-keywords="x" data-ilce="${e.ilce}"
    data-title="${e.ad}" data-tel="${e.tel}" data-dir="https://www.google.com/maps" data-lat="41.01" data-lng="39.58">
    <p><strong>Adres:</strong> <span>DENEME MAHALLES&#x130; NO:1</span></p> <p><strong>Nöbet:</strong> ${e.bas} &#x2013; ${e.bit} </p></div>`;
};

test('Trabzon: kart çevrilir, yinelenen ve saati bozuk kart ayrılır', () => {
  const s = trabzonOku(kart() + kart({ bas: '2027-01-01 18:00:00' }) + kart({ ad: 'B', bit: '' }));
  assert.deepEqual(s.eczaneler, [{
    il: 'trabzon', ilce: 'Akçaabat', ad: 'Örnek Eczanesi', adres: 'Deneme Mahallesi No:1', tel: '+904620000000',
    enlem: 41.01, boylam: 39.58, baslangic: '2027-01-01T08:00:00+03:00', bitis: '2027-01-02T08:00:00+03:00',
  }]);
  assert.equal(s.atilan, 1);
  assert.deepEqual(trabzonOku('<div class="row"></div>').eczaneler, []);
});

test('Trabzon: sayfadaki formla sorulur, akşam yarın da istenir', async () => {
  const cagri = [];
  const s = await cekIl({ kod: 'trabzon', kaynak: 'trabzon' }, {
    yarin: true, simdi: new Date('2027-01-01T18:00:00+03:00'), bekle: async () => {},
    fetch: async (url, { body }) => {
      cagri.push(body && Object.fromEntries(body));
      return new Response(body ? kart() : '<input name="__RequestVerificationToken" type="hidden" value="j" />');
    },
  });
  assert.deepEqual(cagri.slice(1).map((v) => [v.BaslangicTarihi, v.BitisTarihi, v.__RequestVerificationToken]),
    [['2027-01-01', '2027-01-01', 'j'], ['2027-01-02', '2027-01-02', 'j']]);
  assert.deepEqual([s.eczaneler.length, s.yarin.length], [1, 1]);
});

const satir = (tur, ad = 'ÖRNEK ECZANESİ') => `<tr class="ng-scope "><td data-th="ECZANE ADI">${ad}</td><td data-th="İLÇE">KOCASİNAN</td>
  <td data-th="MAHALLE">X</td><td data-th="NÖBET TURU">${tur}</td><td data-th="TELEFON"><a href="tel:03520000000">0 (352) 000 00 00</a></td>
  <td data-th="ADRES">Deneme Sokak, 1/A</td><td><a data-lat="38.72" data-lng="35.49">g</a></td></tr>`;
const sayfa = (...s) => `<table><thead><tr><th>ECZANE ADI</th></tr></thead><tbody>${s.join('')}</tbody></table>`;

test('Kayseri: nöbet türü bitişi belirler', () => {
  const s = kayseriOku(sayfa(satir('24 Saat Açık'), satir('Gece 01.00 kadar açık'), satir('Gece 24.00 kadar açık'), satir('Gece 23.00 kadar açık'), satir('?')), GUN);
  assert.deepEqual(s.eczaneler.map((e) => e.bitis.slice(0, 16)), ['2027-01-02T08:30', '2027-01-02T01:00', '2027-01-02T00:00', '2027-01-01T23:00']);
  assert.deepEqual({ ...s.eczaneler[0], bitis: 0 }, {
    il: 'kayseri', ilce: 'Kocasinan', ad: 'Örnek Eczanesi', adres: 'Deneme Sokak, 1/A', tel: '+903520000000',
    enlem: 38.72, boylam: 35.49, baslangic: '2027-01-01T18:00:00+03:00', bitis: 0,
  });
  assert.equal(s.atilan, 1);
  assert.equal(s.tarihsiz, true);
  assert.throws(() => kayseriOku('<p>bakım</p>', GUN), /değişmiş/);
});

test('Denizli: ilçe addaki ayraçtan ya da adresten bulunur, telefona alan kodu eklenir', () => {
  const k = (adi, adresi, telefonu = '0000000') => ({ adi, adresi, telefonu: telefonu.replace(/^0/, '2'), enlem: '37.78', boylam: '29.08' });
  const s = denizliOku(JSON.stringify({ NobetciEczaneler: { eczane: [
    k('ÖRNEK ECZANESİ', 'DENEME CAD. NO:1 MERKEZEFENDİ'), k('(ÇAL) DENEME', 'ÇAL'), k('ÜÇ', 'PAMUKKALE CAD. MERKEZEFENDİ'), k('DÖRT', 'X SOK.'),
  ] } }), GUN);
  assert.deepEqual(s.eczaneler.map((e) => [e.ad, e.ilce]),
    [['Örnek Eczanesi', 'Merkezefendi'], ['Deneme Eczanesi', 'Çal'], ['Üç Eczanesi', 'Merkezefendi'], ['Dört Eczanesi', 'Merkez']]);
  assert.equal(s.eczaneler[0].tel, '+902582000000');
  assert.deepEqual([s.eczaneler[0].baslangic, s.eczaneler[0].bitis], ['2027-01-01T18:00:00+03:00', '2027-01-02T08:30:00+03:00']);
  assert.equal(s.tarihsiz, true);
  assert.throws(() => denizliOku('{}', GUN), /değişmiş/);
});

test('sabah nöbet değişmeden önce gün, bir önceki gündür', () => {
  assert.equal(nobetGunuSimdi(new Date('2027-01-02T08:29:00+03:00')), '2027-01-01');
  assert.equal(nobetGunuSimdi(new Date('2027-01-02T08:30:00+03:00')), '2027-01-02');
});
