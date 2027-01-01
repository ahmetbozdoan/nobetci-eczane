import fs from 'node:fs';
import path from 'node:path';

/** E-posta gerektiren durumlar. Tek seferlik ret sorun sayılmaz; tekrar çalışması düzeltebilir. */
export function sorunlar(durum, ozet) {
  const liste = [];
  if (ozet.engellendi) liste.push('Kaynak site botu engelledi, çalışma durdu.');
  else if (ozet.denenen > 0 && ozet.kabul.length === 0) liste.push(`Denenen ${ozet.denenen} ilin hiçbiri yenilenemedi.`);
  if (ozet.sureDoldu) liste.push(`Süre doldu, ${ozet.denenen} ilden sonrası denenmedi.`);
  for (const [kod, il] of Object.entries(durum.iller)) {
    if (il.ustUsteRet >= (il.sonRet?.neden === 'bayat' ? 6 : 2)) liste.push(`${kod} listesi üst üste alınamıyor (${il.sonRet.neden}).`);
  }
  return liste;
}

if (import.meta.main) {
  const oku = (ad) => JSON.parse(fs.readFileSync(path.join(process.argv[2], ad), 'utf8'));
  const liste = sorunlar(oku('durum.json'), oku('ozet.json'));
  for (const s of liste) console.error(s);
  process.exitCode = liste.length ? 1 : 0;
}
