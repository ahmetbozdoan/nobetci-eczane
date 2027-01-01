import { denizliCek, kayseriCek, trabzonCek } from './belediye.mjs';
import { edevletCek } from './edevlet.mjs';
import { EngelHatasi } from './iste.mjs';
import { izmirCek } from './izmir.mjs';

const KAYNAKLAR = {
  edevlet: edevletCek, izmir: izmirCek, trabzon: trabzonCek, kayseri: kayseriCek, denizli: denizliCek,
};

/** Geçici hatada bir kez yeniden dener. */
export async function cekIl(il, ortam) {
  const cek = KAYNAKLAR[il.kaynak];
  try {
    return await cek(il, ortam);
  } catch (hata) {
    if (hata instanceof EngelHatasi) throw hata;
    await ortam.bekle(10_000);
    return cek(il, ortam);
  }
}
