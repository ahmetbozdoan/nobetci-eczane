import { denetle } from './denetle.mjs';
import { edevletCek } from './edevlet.mjs';
import { enabizCek } from './enabiz.mjs';
import { EngelHatasi } from './iste.mjs';
import { sade } from './konum.mjs';
import { yedekCek } from './yedek.mjs';

const harf = (s) => sade(s).replace(/eczane(si)?| /g, '');
const ayniAd = (e) => `${harf(e.ilce)}|${harf(e.ad)}`;
const ayniAdres = (e) => `${harf(e.ilce)}|${harf(e.adres)}`;

function yazimFarki(a, b) {
  let onceki = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const satir = [i];
    for (let j = 1; j <= b.length; j++) {
      satir[j] = Math.min(onceki[j] + 1, satir[j - 1] + 1, onceki[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    }
    onceki = satir;
  }
  return onceki[b.length];
}

/** Kaynaklar aynı eczaneyi "Efe" ve "Vereseli Efe" diye yazabiliyor. Yalnız yakınlık yetmez: hastane önünde eczaneler yan yanadır. */
function ayniYerdeBenzerAd(a, b) {
  if (a.enlem === null || b.enlem === null) return false;
  if (Math.abs(a.enlem - b.enlem) > 0.002 || Math.abs(a.boylam - b.boylam) > 0.002) return false;
  const [x, y] = [harf(a.ad), harf(b.ad)];
  return x.includes(y) || y.includes(x) || (Math.min(x.length, y.length) >= 5 && yazimFarki(x, y) <= 2);
}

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
async function resmiCek(il, ortam) {
  const enabiz = await sor('enabiz', enabizCek, il, ortam);
  const nabizda = [...(enabiz?.eczaneler ?? []), ...(enabiz?.yarin ?? [])];
  const adla = new Map(nabizda.map((e) => [ayniAd(e), e]));
  const adresle = new Map(nabizda.filter((e) => harf(e.adres)).map((e) => [ayniAdres(e), e]));
  const esi = (e) => adla.get(ayniAd(e)) ?? adresle.get(ayniAdres(e));

  const edevlet = il.kaynak === 'edevlet' ? await sor('edevlet', edevletCek, il, { ...ortam, esi }) : null;
  if (!enabiz && !edevlet) return null;

  const devlette = [...(edevlet?.eczaneler ?? []), ...(edevlet?.yarin ?? [])];
  const eslesen = new Set(devlette.map(esi));
  const devletteVar = (e) => eslesen.has(esi(e)) || devlette.some((d) => ayniYerdeBenzerAd(d, e));
  // Gece e-Devlet yalnız yeni günü verir; süren nöbetin telefonu önceki çalışmadan bilinir.
  const { telefonlar } = ortam;
  for (const e of devlette) if (e.tel) telefonlar[`${il.kod}|${ayniAd(e)}`] = e.tel;
  for (const e of nabizda) e.tel = telefonlar[`${il.kod}|${ayniAd(e)}`] ?? null;
  const birlesik = (gun) => tekle([...(edevlet?.[gun] ?? []), ...(enabiz?.[gun] ?? []).filter((e) => !devletteVar(e))]);
  const eczaneler = birlesik('eczaneler');
  const bugunku = new Set(eczaneler.map((e) => `${ayniAd(e)}|${e.bitis}`));
  return {
    eczaneler,
    atilan: (enabiz?.atilan ?? 0) + (edevlet?.atilan ?? 0),
    yarin: birlesik('yarin').filter((e) => !bugunku.has(`${ayniAd(e)}|${e.bitis}`)),
  };
}

/** Resmî liste tek başına yayımlanamıyorsa (boş, bitmiş, ilçeleri eksik) yedek kaynağa bakılır; o daha iyi değilse resmî liste kalır. */
export async function cekIl(il, ortam) {
  const yeter = (s) => s && denetle(s, null, ortam.simdi(), il.ilceSayisi).kabul;
  const resmi = il.kaynak === 'yedek' ? null : await resmiCek(il, ortam);
  if (yeter(resmi)) return resmi;
  const yedek = await sor('yedek', yedekCek, il, ortam);
  if (!resmi && !yedek) throw new Error('hiçbir kaynak yanıt vermedi');
  if (!resmi) return yedek;
  return yeter(yedek) ? { ...yedek, yarin: resmi.yarin } : resmi;
}
