import { iste } from './iste.mjs';
import { basHarf, eczaneAdi, konum, metin, telefon } from './metin.mjs';

const ADIM_ARASI = 1000;
const saat = (gun, s) => `${gun}T${s}:00+03:00`;
const gunEkle = (gun, n) => new Date(Date.parse(`${gun}T00:00:00Z`) + n * 24 * 3600_000).toISOString().slice(0, 10);

/** Sabah 08:30'dan önce hâlâ bir önceki günün nöbeti sürer. */
export const nobetGunuSimdi = (simdi) => new Date(simdi.getTime() + (3 - 8.5) * 3600_000).toISOString().slice(0, 10);

const sonucla = (eczaneler, atilan, ek) => ({
  eczaneler, atilan, telsiz: eczaneler.filter((e) => e.tel === null).length, yarin: [], ...ek,
});

// --- Trabzon: kartlarda başlangıç ve bitiş yazar ---

export function trabzonOku(html) {
  const eczaneler = new Map();
  let atilan = 0;
  for (const kart of html.split(/<div class="eczane-card/).slice(1)) {
    const alan = (ad) => metin(kart.match(new RegExp(`data-${ad}="([^"]*)"`))?.[1]);
    const ad = eczaneAdi(alan('title'));
    const z = metin(kart).match(/(\d{4}-\d\d-\d\d) (\d\d:\d\d):\d\d – (\d{4}-\d\d-\d\d) (\d\d:\d\d):\d\d/);
    if (!ad || !z) {
      atilan++;
      continue;
    }
    const ilce = basHarf(alan('ilce')) || 'Merkez';
    // Kaynak bazı eczaneleri iki kez, ikincisini daha geç başlayan nöbetle verir; ilki yeter.
    const anahtar = `${ilce}|${ad}|${z[3]}`;
    if (eczaneler.has(anahtar)) continue;
    eczaneler.set(anahtar, {
      il: 'trabzon', ilce, ad, adres: basHarf(metin(kart.match(/Adres:<\/strong>\s*<span>([\s\S]*?)<\/span>/)?.[1])),
      tel: telefon(alan('tel')), ...konum(alan('lat'), alan('lng')), baslangic: saat(z[1], z[2]), bitis: saat(z[3], z[4]),
    });
  }
  return sonucla([...eczaneler.values()], atilan);
}

export async function trabzonCek(_il, { fetch, bekle, simdi, yarin }) {
  const oturum = iste(fetch);
  const form = (await oturum('https://www.trabzon.bel.tr/NobetciEczaneler')).govde;
  const jeton = form.match(/name="__RequestVerificationToken"[^>]*value="([^"]+)"/)?.[1];
  if (!jeton) throw new Error('Trabzon sayfası değişmiş');
  const liste = async (gun) => {
    await bekle(ADIM_ARASI);
    const veri = { BaslangicTarihi: gun, BitisTarihi: gun, Ilce: '', __RequestVerificationToken: jeton };
    return trabzonOku((await oturum('https://www.trabzon.bel.tr/Web/_NobetciEczanelerGetir', veri)).govde);
  };
  const gun = nobetGunuSimdi(simdi);
  const bugun = await liste(gun);
  return { ...bugun, yarin: yarin ? (await liste(gunEkle(gun, 1))).eczaneler : [] };
}

// --- Kayseri ve Denizli listenin gününü yazmaz; bayat liste `tarihsiz` işaretiyle denetlenir ---

// Başlangıç da yazmıyor. Gündüz açık olduğu kesin bilinmeyen eczane açık gösterilmesin diye akşam başlar.
const BASLANGIC = '18:00';
const BITIS = '08:30';

export function kayseriOku(html, gun) {
  if (!html.includes('ECZANE ADI')) throw new Error('Kayseri sayfası değişmiş');
  const eczaneler = [];
  let atilan = 0;
  for (const satir of html.split(/<tr[^>]*>/).filter((s) => s.includes('data-th="ECZANE ADI"'))) {
    const alan = (ad) => metin(satir.match(new RegExp(`data-th="${ad}">([\\s\\S]*?)</td>`))?.[1]);
    const ad = eczaneAdi(alan('ECZANE ADI'));
    const tur = alan('NÖBET TURU');
    const kadar = tur.match(/(\d\d)[.:](\d\d) kadar/);
    let bitis = /24 saat/i.test(tur) ? saat(gunEkle(gun, 1), BITIS) : null;
    if (kadar) {
      const s = kadar[1] === '24' ? '00' : kadar[1];
      bitis = saat(s > BASLANGIC.slice(0, 2) ? gun : gunEkle(gun, 1), `${s}:${kadar[2]}`);
    }
    if (!ad || !bitis) {
      atilan++;
      continue;
    }
    eczaneler.push({
      il: 'kayseri', ilce: basHarf(alan('İLÇE')) || 'Merkez', ad, adres: basHarf(alan('ADRES')), tel: telefon(alan('TELEFON')),
      ...konum(satir.match(/data-lat="([^"]*)"/)?.[1], satir.match(/data-lng="([^"]*)"/)?.[1]), baslangic: saat(gun, BASLANGIC), bitis,
    });
  }
  return sonucla(eczaneler, atilan, { tarihsiz: true });
}

export const kayseriCek = async (_il, { fetch, simdi }) =>
  kayseriOku((await iste(fetch)('https://www.kayseri.bel.tr/nobetci-eczane')).govde, nobetGunuSimdi(simdi));

const DENIZLI = ['Merkezefendi', 'Pamukkale', 'Acıpayam', 'Babadağ', 'Baklan', 'Bekilli', 'Beyağaç', 'Bozkurt', 'Buldan', 'Çal',
  'Çameli', 'Çardak', 'Çivril', 'Güney', 'Honaz', 'Kale', 'Sarayköy', 'Serinhisar', 'Tavas'];

export function denizliOku(govde, gun) {
  const kayitlar = JSON.parse(govde).NobetciEczaneler?.eczane;
  if (!Array.isArray(kayitlar)) throw new Error('Denizli verisi değişmiş');
  const eczaneler = [];
  for (const k of kayitlar) {
    // Merkez dışındaki ilçe, adın başında ayraç içinde: "(ÇAL) ÖRNEK". Merkezdekinde adresin sonunda.
    const [, ayrac, hamAd] = metin(k.adi).match(/^(?:\(([^)]*)\))?\s*(.*)$/);
    const ad = eczaneAdi(hamAd);
    if (!ad) continue;
    const kelimeler = basHarf(metin(k.adresi)).split(/[^\p{L}]+/u);
    const ilce = ayrac ? basHarf(ayrac.trim()) : kelimeler.findLast((s) => DENIZLI.includes(s)) ?? 'Merkez';
    const tel = String(k.telefonu ?? '').replace(/\D/g, '');
    eczaneler.push({
      il: 'denizli', ilce, ad, adres: basHarf(metin(k.adresi)), tel: telefon(tel.length === 7 ? `258${tel}` : tel),
      ...konum(k.enlem, k.boylam), baslangic: saat(gun, BASLANGIC), bitis: saat(gunEkle(gun, 1), BITIS),
    });
  }
  return sonucla(eczaneler, kayitlar.length - eczaneler.length, { tarihsiz: true });
}

export const denizliCek = async (_il, { fetch, simdi }) =>
  denizliOku((await iste(fetch)('https://mobil.denizli.bel.tr/jsonService.ashx?s=Eczane')).govde, nobetGunuSimdi(simdi));
