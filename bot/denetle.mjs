import { sade } from './konum.mjs';

export const nobetGunu = (e) => e.baslangic.slice(0, 10);

/** En kalabalık nöbet gününün kayıt sayısı. Gece yarısından sonra kaynak iki günü birlikte verebilir. */
export function gunSayisi(eczaneler) {
  const gunler = new Map();
  for (const e of eczaneler) gunler.set(nobetGunu(e), (gunler.get(nobetGunu(e)) ?? 0) + 1);
  return Math.max(0, ...gunler.values());
}

/**
 * Kaynak bir ilin yalnız birkaç ilçesini verebiliyor (2 Ocak 2027: İstanbul'un 39 ilçesinden 4'ü). Öyle bir liste
 * öbür ilçelerdekilere yakınlarında nöbetçi yokmuş gibi görünür. Sayısı bilinmeyen ilde sınır yoktur.
 */
export function ilceEksik(eczaneler, ilceSayisi = 0) {
  const gunler = new Map();
  for (const e of eczaneler) {
    const gun = nobetGunu(e);
    if (!gunler.has(gun)) gunler.set(gun, new Set());
    gunler.get(gun).add(sade(e.ilce));
  }
  return Math.max(0, ...[...gunler.values()].map((g) => g.size)) < ilceSayisi / 2;
}

const suruyor = (e, simdi) => Date.parse(e.bitis) > simdi.getTime();

function ortanca(sayilar) {
  const s = [...sayilar].sort((a, b) => a - b);
  const orta = s.length >> 1;
  return s.length % 2 ? s[orta] : (s[orta - 1] + s[orta]) / 2;
}

/** Bir ilin yeni verisi yayımlanabilir mi? Ret nedeni: bos, gecmis, eksik, ilce, az. */
export function denetle({ eczaneler, atilan }, onceki, simdi, ilceSayisi) {
  const ret = (neden) => ({ kabul: false, neden });
  const sayi = gunSayisi(eczaneler);
  if (sayi === 0) return ret('bos');
  if (!eczaneler.some((e) => suruyor(e, simdi))) return ret('gecmis');

  const cokAtilan = atilan >= 2 && atilan > (eczaneler.length + atilan) * 0.1;
  if (cokAtilan) return ret('eksik');
  if (ilceEksik(eczaneler, ilceSayisi)) return ret('ilce');

  if (onceki?.sayilar.length && sayi < ortanca(onceki.sayilar) / 2) {
    // Pazar ya da bayram sonrası düşüş gerçektir. İkinci düşük sayı ilkine yakınsa ya da
    // gösterecek eski nöbet kalmadıysa kabul edilir; yoksa il günlerce boş kalabilir.
    const { azSayi } = onceki;
    const ikinci = azSayi !== null;
    const yakin = ikinci && Math.abs(sayi - azSayi) <= azSayi * 0.25;
    const eskiBitti = !onceki.eczaneler.some((e) => suruyor(e, simdi));
    if (!(yakin || (ikinci && eskiBitti))) return ret('az');
  }
  return { kabul: true, neden: null };
}

/** Yeni liste geçerlidir; önceki nöbet gününden kalıp hâlâ süren kayıtlar da korunur. */
export function birlestir(eski, yeni, simdi) {
  const ilkGun = yeni.map(nobetGunu).sort()[0];
  return [...eski.filter((e) => suruyor(e, simdi) && nobetGunu(e) < ilkGun), ...yeni];
}
