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

// Görülen en uzun nöbet 24 saat. Yanlış yazılmış bitiş, eczaneyi günlerce nöbetçi göstermesin.
const EN_UZUN_NOBET = 36 * 3600_000;

function saatler(kayit) {
  const saat = [kayit].flat()[0];
  const baslangic = zaman(saat?.validFrom);
  const bitis = zaman(saat?.validThrough);
  const sure = Date.parse(bitis) - Date.parse(baslangic);
  return sure > 0 && sure <= EN_UZUN_NOBET ? { baslangic, bitis } : null;
}

const sade = (ad) => ad.toLocaleLowerCase('tr').replaceAll('ı', 'i').normalize('NFD').replace(/[^a-z]/g, '');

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
      // Metin içindeki ham satır sonu JSON'u bozar; boşluğa çevirmek anlamı değiştirmez.
      eczaneBul(JSON.parse(govde.replace(/[\u0000-\u001f]/g, ' ')), bulunan);
    } catch {
      // Bozuk blok diğerlerini engellemesin; kayıt eksilirse denetim yakalar.
    }
  }
  const eczaneler = [];
  let atilan = 0;
  for (const e of bulunan) {
    const ad = metin(e.name);
    const nobet = saatler(e.openingHoursSpecification);
    const bolge = sade(metin(e.address?.addressRegion));
    if (!ad || !nobet || (bolge && bolge !== kod)) {
      atilan++;
      continue;
    }
    eczaneler.push({
      il: kod,
      // Kaynak, büyükşehir olmayan illerin merkez ilçesini boş bırakıyor.
      ilce: metin(e.address?.addressLocality) || 'Merkez',
      ad,
      adres: metin(e.address?.streetAddress),
      tel: metin(e.telephone) || null,
      ...konum(e.geo),
      ...nobet,
    });
  }
  return { eczaneler, atilan, telsiz: eczaneler.filter((e) => e.tel === null).length };
}
