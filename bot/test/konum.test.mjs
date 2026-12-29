import { test } from 'node:test';
import assert from 'node:assert/strict';
import { yerAnahtari, konumuSina } from '../konum.mjs';

const e = (ek) => ({ il: 'ankara', ilce: 'Çankaya', ad: 'X', enlem: 39.92, boylam: 32.85, ...ek });

test('kaynağın ve sınır verisinin yazımı aynı anahtara iner', () => {
  assert.equal(yerAnahtari('bolu', 'Merkez'), yerAnahtari('Bolu', 'Bolu Merkez'));
  assert.equal(yerAnahtari('igdir', 'Merkez'), yerAnahtari('Iğdır', 'Iğdır Merkez'));
  assert.equal(yerAnahtari('sanliurfa', 'Eyyübiye'), yerAnahtari('Şanlıurfa', 'Eyyübiye'));
});

test('ilçesinin içindeki konum olduğu gibi kalır', () => {
  const k = e();
  assert.equal(konumuSina(k), k);
});

test('ilçesinin 10 km dışına düşen konum silinir, kaydın geri kalanı kalır', () => {
  assert.deepEqual(konumuSina(e({ enlem: 40.25 })), e({ enlem: null, boylam: null }));
});

test('sınırı az aşan konum kalır, çünkü ilçe etiketi eski olabilir', () => {
  const k = e({ il: 'hakkari', ilce: 'Şemdinli', enlem: 37.06, boylam: 44.33 });
  assert.equal(konumuSina(k), k);
});

test('konumu olmayan ya da ilçesi bilinmeyen kayda dokunulmaz', () => {
  for (const k of [e({ enlem: null, boylam: null }), e({ il: 'kktc', ilce: 'Girne', enlem: 35.3, boylam: 33.3 })]) assert.equal(konumuSina(k), k);
});
