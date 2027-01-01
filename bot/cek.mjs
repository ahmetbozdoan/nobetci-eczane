import { edevletCek } from './edevlet.mjs';
import { enabizCek } from './enabiz.mjs';
import { EngelHatasi } from './iste.mjs';
import { sade } from './konum.mjs';

const harf = (s) => sade(s).replace(/eczanesi| /g, '');
const ayniAd = (e) => `${harf(e.ilce)}|${harf(e.ad)}`;
const ayniAdres = (e) => `${harf(e.ilce)}|${harf(e.adres)}`;

/** Aynı eczanenin aynı saatte biten ikinci kaydı atılır. */
function tekle(eczaneler) {
  const gorulen = new Set();
  return eczaneler.filter((e) => {
    const anahtar = `${ayniAd(e)}|${e.bitis}`;
    return !gorulen.has(anahtar) && gorulen.add(anahtar);
  });
}

/** Geçici hatada bir kez yeniden dener. Botu istemeyen kaynağa bu çalışmada bir daha gidilmez. */
async function sor(ad, cek, il, ortam) {
  if (ortam.engelli.has(ad)) return null;
  try {
    try {
      return await cek(il, ortam);
    } catch (hata) {
      if (hata instanceof EngelHatasi) throw hata;
      await ortam.bekle(10_000);
      return await cek(il, ortam);
    }
  } catch (hata) {
    if (hata instanceof EngelHatasi) ortam.engelli.add(ad);
    return null;
  }
}

/**
 * e-Nabız konumu, e-Devlet telefonu verir; ikisinde de bulunmayan eczaneler olduğu için listeler birleştirilir.
 * Biri yanıt vermezse öbürü yeter.
 */
export async function cekIl(il, ortam) {
  const enabiz = await sor('enabiz', enabizCek, il, ortam);
  const nabizda = [...(enabiz?.eczaneler ?? []), ...(enabiz?.yarin ?? [])];
  const adla = new Map(nabizda.map((e) => [ayniAd(e), e]));
  const adresle = new Map(nabizda.filter((e) => harf(e.adres)).map((e) => [ayniAdres(e), e]));
  const esi = (e) => adla.get(ayniAd(e)) ?? adresle.get(ayniAdres(e));

  const edevlet = il.kaynak === 'edevlet' ? await sor('edevlet', edevletCek, il, { ...ortam, esi }) : null;
  if (!enabiz && !edevlet) throw new Error('iki kaynak da yanıt vermedi');

  const eslesen = new Set([...(edevlet?.eczaneler ?? []), ...(edevlet?.yarin ?? [])].map(esi));
  const birlesik = (gun) => tekle([...(edevlet?.[gun] ?? []), ...(enabiz?.[gun] ?? []).filter((e) => !eslesen.has(esi(e)))]);
  const eczaneler = birlesik('eczaneler');
  const bugunku = new Set(eczaneler.map((e) => `${ayniAd(e)}|${e.bitis}`));
  return {
    eczaneler,
    atilan: (enabiz?.atilan ?? 0) + (edevlet?.atilan ?? 0),
    yarin: birlesik('yarin').filter((e) => !bugunku.has(`${ayniAd(e)}|${e.bitis}`)),
  };
}
