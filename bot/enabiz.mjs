import { iste } from './iste.mjs';
import { basHarf, eczaneAdi, konum, metin } from './metin.mjs';

const ADRES = 'https://enabiz.gov.tr/NobetciEczane';
// Görülen en uzun olağan nöbet 24 saat. Yanlış yazılmış bitiş, eczaneyi günlerce nöbetçi göstermesin.
const EN_UZUN_NOBET = 36 * 3600_000;

function zaman(ham) {
  const b = ham.match(/^(\d\d)-(\d\d)-(\d{4}) (\d\d:\d\d)$/);
  const an = b && `${b[3]}-${b[2]}-${b[1]}T${b[4]}:00+03:00`;
  return an && !Number.isNaN(Date.parse(an)) ? an : null;
}

/** e-Nabız konumu verir, telefonu vermez. */
export function enabizOku(html, kod) {
  const govde = html.match(/id="tblnEczaneler"[\s\S]*?<tbody>([\s\S]*?)<\/tbody>/)?.[1];
  if (govde === undefined) throw new Error('e-Nabız sayfası değişmiş: tablo yok');
  const eczaneler = [];
  let atilan = 0;
  for (const satir of govde.split(/<tr(?=[\s>])/).slice(1)) {
    const h = satir.split(/<td[^>]*>/).slice(1).map(metin);
    const ad = eczaneAdi(h[1]);
    const baslangic = zaman(h[3] ?? '');
    const bitis = zaman(h[4] ?? '');
    const sure = Date.parse(bitis) - Date.parse(baslangic);
    if (!ad || !(sure > 0 && sure <= EN_UZUN_NOBET)) {
      atilan++;
      continue;
    }
    const [, enlem, boylam] = satir.match(/initEczaneMap\('([^']*)', '([^']*)'/) ?? [];
    eczaneler.push({
      il: kod, ilce: basHarf(h[0]) || 'Merkez', ad, adres: basHarf(h[2]), tel: null, ...konum(enlem, boylam), baslangic, bitis,
    });
  }
  return { eczaneler, atilan };
}

/** Yarının sayfası bugünküleri de içerir; ayıklama birleştirmede yapılır. */
export async function enabizCek(il, { fetch, bekle, yarin }) {
  const oturum = iste(fetch);
  const gun = async (n) => enabizOku((await oturum(`${ADRES}?ilKodu=${il.plaka}&ilceKodu=Tumu&nobetGunu=${n}`)).govde, il.kod);
  const bugun = await gun(0);
  if (!yarin) return { ...bugun, yarin: [] };
  await bekle(1000);
  return { ...bugun, yarin: (await gun(1)).eczaneler };
}
