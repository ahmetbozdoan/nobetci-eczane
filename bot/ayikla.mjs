const BLOK = /<script\b[^>]*application\/ld\+json[^>]*>([\s\S]*?)<\/script>/gi;
const DILIMLI_ZAMAN = /^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d)?([+-]\d\d:\d\d|Z)$/;
const KACIS = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };

function metin(deger) {
  if (typeof deger !== 'string') return '';
  return deger
    .replace(/&(?:#(\d+)|#x([\da-f]+)|([a-z]+));/gi, (tam, on, onalti, ad) => {
      if (ad) return KACIS[ad.toLowerCase()] ?? tam;
      const kod = on ? Number(on) : parseInt(onalti, 16);
      return kod <= 0x10ffff ? String.fromCodePoint(kod) : tam;
    })
    .replace(/\s+/g, ' ')
    .trim();
}

function zaman(deger) {
  return typeof deger === 'string' && DILIMLI_ZAMAN.test(deger) && !Number.isNaN(Date.parse(deger)) ? deger : null;
}

function konum(geo) {
  const enlem = Number(geo?.latitude);
  const boylam = Number(geo?.longitude);
  // Türkiye ve KKTC'yi içine alan kutu; dışındaki değer kaynak hatasıdır.
  const gecerli = enlem >= 34.5 && enlem <= 42.5 && boylam >= 25.5 && boylam <= 45;
  return gecerli ? { enlem, boylam } : { enlem: null, boylam: null };
}

function eczaneBul(dugum, bulunan) {
  if (Array.isArray(dugum)) {
    for (const oge of dugum) eczaneBul(oge, bulunan);
  } else if (dugum && typeof dugum === 'object') {
    if ([dugum['@type']].flat().includes('Pharmacy')) bulunan.push(dugum);
    for (const oge of Object.values(dugum)) eczaneBul(oge, bulunan);
  }
}

/** İl sayfasındaki ld+json bloklarından eczane kayıtlarını çıkarır. */
export function ayikla(html, kod) {
  const bulunan = [];
  for (const [, govde] of html.matchAll(BLOK)) {
    try {
      eczaneBul(JSON.parse(govde), bulunan);
    } catch {
      // Bozuk blok diğerlerini engellemesin; kayıt eksilirse denetim yakalar.
    }
  }
  const eczaneler = [];
  let atilan = 0;
  for (const e of bulunan) {
    const ad = metin(e.name);
    const saat = [e.openingHoursSpecification].flat()[0];
    const baslangic = zaman(saat?.validFrom);
    const bitis = zaman(saat?.validThrough);
    if (!ad || !baslangic || !bitis) {
      atilan++;
      continue;
    }
    eczaneler.push({
      il: kod,
      ilce: metin(e.address?.addressLocality),
      ad,
      adres: metin(e.address?.streetAddress),
      tel: metin(e.telephone) || null,
      ...konum(e.geo),
      baslangic,
      bitis,
    });
  }
  return { eczaneler, atilan, telsiz: eczaneler.filter((e) => e.tel === null).length };
}
