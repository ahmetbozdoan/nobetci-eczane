export const nobetGunu = (e) => e.baslangic.slice(0, 10);

const suruyor = (e, simdi) => Date.parse(e.bitis) > simdi.getTime();

function ortanca(sayilar) {
  const s = [...sayilar].sort((a, b) => a - b);
  const orta = s.length >> 1;
  return s.length % 2 ? s[orta] : (s[orta - 1] + s[orta]) / 2;
}

/** Bir ilin yeni verisi yayımlanabilir mi? Ret nedeni: bos, gecmis, bayat, eksik, az. */
export function denetle({ eczaneler, atilan, telsiz, tarihsiz }, onceki, simdi) {
  const ret = (neden) => ({ kabul: false, neden });
  const sayi = eczaneler.length;
  if (sayi === 0) return ret('bos');
  if (!eczaneler.some((e) => suruyor(e, simdi))) return ret('gecmis');

  // Gününü yazmayan kaynak sabah hâlâ dünün listesini gösteriyor olabilir: dünküyle aynıysa beklenir.
  if (tarihsiz) {
    const ad = (e) => `${e.ilce}|${e.ad}`;
    const gun = nobetGunu(eczaneler[0]);
    const dunku = new Set((onceki?.eczaneler ?? []).filter((e) => nobetGunu(e) < gun).map(ad));
    if (eczaneler.every((e) => dunku.has(ad(e)))) return ret('bayat');
  }

  // Telefonsuz eczane yine işe yarar; ama çoğunluk telefonsuzsa sayfanın biçimi değişmiştir.
  const cokAtilan = atilan >= 2 && atilan > (sayi + atilan) * 0.1;
  const cokTelsiz = telsiz >= 5 && telsiz > sayi / 2;
  if (cokAtilan || cokTelsiz) return ret('eksik');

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
