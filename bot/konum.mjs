import { readFileSync } from 'node:fs';

const KUTULAR = JSON.parse(readFileSync(new URL('./ilce-kutulari.json', import.meta.url), 'utf8'));
const EN_COK_KM = 10;

export const sade = (s) => s.toLocaleLowerCase('tr').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/ı/g, 'i').replace(/[^a-z0-9]+/g, ' ').trim();

/** Kaynak "Merkez", sınır verisi "Bolu Merkez" yazar; ikisi aynı anahtara iner. */
export const yerAnahtari = (il, ilce) => {
  const i = sade(il), d = sade(ilce);
  return `${i}|${d === `${i} merkez` || d === i ? 'merkez' : d}`;
};

/**
 * Kaynakta ilçesinden çok uzağa düşen konumlar var; kişiyi yanlış yere götürür. Böyle kaydın yalnız konumu silinir.
 * Az taşan konuma dokunulmaz: kaynağın ilçe etiketi eski olabilir (Derecik hâlâ Şemdinli yazıyor).
 */
export function konumuSina(e) {
  const kutu = KUTULAR[yerAnahtari(e.il, e.ilce)];
  if (!kutu || e.enlem === null) return e;
  const [guney, bati, kuzey, dogu] = kutu;
  const dikey = Math.max(guney - e.enlem, 0, e.enlem - kuzey) * 111;
  const yatay = Math.max(bati - e.boylam, 0, e.boylam - dogu) * 111 * Math.cos((e.enlem * Math.PI) / 180);
  return Math.hypot(dikey, yatay) > EN_COK_KM ? { ...e, enlem: null, boylam: null } : e;
}
