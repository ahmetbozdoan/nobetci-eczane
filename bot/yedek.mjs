import { iste } from './iste.mjs';
import { sade } from './konum.mjs';
import { basHarf, eczaneAdi, konum, metin, telefon } from './metin.mjs';

const ADRES = 'https://nobetcieczane.org/';
const BLOK = /<script\b[^>]*application\/ld\+json[^>]*>([\s\S]*?)<\/script>/gi;
const DILIMLI_ZAMAN = /^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d)?([+-]\d\d:\d\d|Z)$/;
// Görülen en uzun olağan nöbet 24 saat. Yanlış yazılmış bitiş, eczaneyi günlerce nöbetçi göstermesin.
const EN_UZUN_NOBET = 36 * 3600_000;

function saatler(kayit) {
  const { validFrom: baslangic, validThrough: bitis } = [kayit].flat()[0] ?? {};
  if (!DILIMLI_ZAMAN.test(baslangic) || !DILIMLI_ZAMAN.test(bitis)) return null;
  const sure = Date.parse(bitis) - Date.parse(baslangic);
  return sure > 0 && sure <= EN_UZUN_NOBET ? { baslangic, bitis } : null;
}

function eczaneBul(dugum, bulunan) {
  if (!dugum || typeof dugum !== 'object') return;
  if ([dugum['@type']].flat().includes('Pharmacy')) bulunan.push(dugum);
  for (const oge of Object.values(dugum)) eczaneBul(oge, bulunan);
}

/** İl sayfasındaki ld+json bloklarından eczane kayıtlarını çıkarır. */
export function yedekOku(html, kod) {
  const bulunan = [];
  for (const [, govde] of html.matchAll(BLOK)) {
    try {
      // Metin içindeki ham satır sonu JSON'u bozar; boşluğa çevirmek anlamı değiştirmez.
      eczaneBul(JSON.parse(govde.replace(/[\u0000-\u001f]/g, ' ')), bulunan);
    } catch {
      // Bozuk blok diğerlerini engellemesin; kayıt eksilirse denetim yakalar.
    }
  }
  const eczaneler = [];
  let atilan = 0;
  for (const e of bulunan) {
    const ad = eczaneAdi(e.name);
    const nobet = saatler(e.openingHoursSpecification);
    const bolge = sade(metin(e.address?.addressRegion));
    if (!ad || !nobet || (bolge && bolge !== kod)) {
      atilan++;
      continue;
    }
    eczaneler.push({
      // Site, büyükşehir olmayan illerin merkez ilçesini boş bırakıyor.
      il: kod, ilce: basHarf(metin(e.address?.addressLocality)) || 'Merkez', ad, adres: basHarf(metin(e.address?.streetAddress)),
      tel: telefon(e.telephone), ...konum(e.geo?.latitude, e.geo?.longitude), ...nobet,
    });
  }
  return { eczaneler, atilan };
}

/** Resmî kaynakların vermediği il için. Yarının listesi yoktur. */
export async function yedekCek(il, { fetch }) {
  const { govde, url } = await iste(fetch)(ADRES + il.kod);
  // Yönlendirme başka ilin sayfasına götürebilir.
  if (url !== ADRES + il.kod) throw new Error('yedek kaynak başka sayfaya yönlendirdi');
  return { ...yedekOku(govde, il.kod), yarin: [] };
}
