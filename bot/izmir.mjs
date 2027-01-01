import { iste } from './iste.mjs';
import { basHarf, eczaneAdi, konum, metin, telefon } from './metin.mjs';

const ADRES = 'https://openapi.izmir.bel.tr/api/ibb/nobetcieczaneler';

const ILCELER = ['Aliağa', 'Balçova', 'Bayındır', 'Bayraklı', 'Bergama', 'Beydağ', 'Bornova', 'Buca', 'Çeşme', 'Çiğli',
  'Dikili', 'Foça', 'Gaziemir', 'Güzelbahçe', 'Karabağlar', 'Karaburun', 'Karşıyaka', 'Kemalpaşa', 'Kınık', 'Kiraz',
  'Konak', 'Menderes', 'Menemen', 'Narlıdere', 'Ödemiş', 'Seferihisar', 'Selçuk', 'Tire', 'Torbalı', 'Urla'];

// Kaynak ilçe yerine eczacı odasının nöbet bölgesini veriyor. İlçe adıyla başlamayan bölgeler burada.
const BOLGELER = {
  'Altındağ': 'Bornova', 'Çamdibi': 'Bornova', 'Pınarbaşı': 'Bornova', 'Atatürk': 'Bornova', 'Atatürk Osmangazi': 'Bornova',
  'Basın Sitesi': 'Konak', 'Eşrefpaşa': 'Konak', 'Gültepe': 'Konak', 'Üçyol': 'Konak', 'Yenişehir': 'Konak',
  'Alsancak': 'Konak', 'Alsancak-Basmane': 'Konak', 'Hatay': 'Konak', 'Mithatpaşa': 'Konak',
  'Bozyaka': 'Karabağlar', 'Yeşilyurt': 'Karabağlar', 'Eskiizmir-Cennetçeşme': 'Karabağlar',
  'Gediz': 'Buca', 'Evka 1': 'Buca', 'Şirinyer': 'Buca', 'Gümüşpala': 'Bayraklı', 'Sarnıç': 'Gaziemir',
  'Ayrancılar': 'Torbalı', 'Eski Foça': 'Foça', 'Yeni Foça': 'Foça', 'Mordoğan': 'Karaburun', 'Yeni Şakran': 'Aliağa',
  'Çandarlı': 'Dikili', 'Zeytinalanı': 'Urla', 'Ürkmez': 'Seferihisar',
};

/** Bilinmeyen bölge adı olduğu gibi yazılır: kişi yine yeri anlar. */
export function ilcesi(ham) {
  const bolge = basHarf(metin(ham));
  return BOLGELER[bolge] ?? ILCELER.find((i) => bolge === i || bolge.startsWith(`${i} `) || bolge.startsWith(`${i}-`)) ?? bolge;
}

const ertesi = (gun) => new Date(Date.parse(`${gun}T00:00:00Z`) + 24 * 3600_000).toISOString().slice(0, 10);

/**
 * Kaynak yalnız günü verir; nöbet günü 09:00'dan ertesi 09:00'a sayılır. Açıklamadaki "24:00'DEN SONRA- ÇAMDİBİ",
 * eczanenin o saatte kapandığını ve nöbetin başka bölgeye geçtiğini söyler.
 */
function nobet(tarih, aciklama) {
  const gun = typeof tarih === 'string' && /^\d{4}-\d\d-\d\dT/.test(tarih) ? tarih.slice(0, 10) : null;
  if (!gun || Number.isNaN(Date.parse(gun))) return null;
  const [, saat, dakika] = metin(aciklama).match(/(\d\d)[:.](\d\d)/) ?? [null, '09', '00'];
  if (Number(saat) > 24 || Number(dakika) > 59) return null;
  const s = saat === '24' ? '00' : saat;
  return { baslangic: `${gun}T09:00:00+03:00`, bitis: `${s > '09' ? gun : ertesi(gun)}T${s}:${dakika}:00+03:00` };
}

export function izmirOku(govde) {
  const kayitlar = JSON.parse(govde);
  if (!Array.isArray(kayitlar)) throw new Error('İzmir verisi değişmiş');
  const eczaneler = [];
  for (const k of kayitlar) {
    const ad = eczaneAdi(k.Adi);
    const saat = nobet(k.Tarih, k.BolgeAciklama);
    if (!ad || !saat) continue;
    // Kaynakta X enlem, Y boylamdır.
    eczaneler.push({
      il: 'izmir', ilce: ilcesi(k.Bolge), ad, adres: basHarf(metin(k.Adres)), tel: telefon(k.Telefon),
      ...konum(k.LokasyonX, k.LokasyonY), ...saat,
    });
  }
  return {
    eczaneler, atilan: kayitlar.length - eczaneler.length, telsiz: eczaneler.filter((e) => e.tel === null).length, yarin: [],
  };
}

export const izmirCek = async (_il, { fetch }) => izmirOku((await iste(fetch)(ADRES)).govde);
