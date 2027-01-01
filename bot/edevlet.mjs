import { iste } from './iste.mjs';
import { basHarf, eczaneAdi, konum, metin, telefon } from './metin.mjs';

const SAYFA = 'https://www.turkiye.gov.tr/saglik-titck-nobetci-eczane-sorgulama';
const ADIM_ARASI = 1000;
const KUYRUK_ARASI = 2000;
const KUYRUK_DENEME = 15;
// Görülen en uzun olağan nöbet 24 saat. Yanlış yazılmış bitiş, eczaneyi günlerce nöbetçi göstermesin.
const EN_UZUN_NOBET = 36 * 3600_000;

const bul = (html, desen, ne) => {
  const b = html.match(desen);
  if (!b) throw new Error(`e-Devlet sayfası değişmiş: ${ne} yok`);
  return b[1];
};

function zaman(ham) {
  const b = ham.match(/^(\d\d:\d\d) (\d\d)\/(\d\d)\/(\d{4})$/);
  const an = b && `${b[4]}-${b[3]}-${b[2]}T${b[1]}:00+03:00`;
  return an && !Number.isNaN(Date.parse(an)) ? an : null;
}

/** Sonuç sayfasındaki tabloyu okur. `sira`, kaydın harita sayfasındaki numarasıdır. */
export function tabloOku(html, kod) {
  if (html.includes('nöbetçi eczane bulunamadı')) return { eczaneler: [], atilan: 0 };
  const govde = bul(html, /<table[^>]*id="searchTable"[\s\S]*?<tbody>([\s\S]*?)<\/tbody>/, 'tablo');
  const eczaneler = [];
  let atilan = 0;
  for (const satir of govde.split(/<tr[^>]*>/).slice(1)) {
    // Kaynak bazı hücreleri kapatmıyor; hücre, bir sonrakinin başladığı yerde biter.
    const h = satir.split(/<td[^>]*>/).slice(1).map(metin);
    const baslangic = zaman(h[4] ?? '');
    const bitis = zaman(h[5] ?? '');
    const sure = Date.parse(bitis) - Date.parse(baslangic);
    const sira = satir.match(/harita=Goster&(?:amp;)?index=(\d+)/)?.[1];
    if (!h[1] || h[6] !== 'Onaylanmış' || !(sure > 0 && sure <= EN_UZUN_NOBET)) {
      atilan++;
      continue;
    }
    eczaneler.push({
      il: kod, ilce: basHarf(h[0]) || 'Merkez', ad: eczaneAdi(h[1]), adres: basHarf(h[2]), tel: telefon(h[3]),
      enlem: null, boylam: null, baslangic, bitis, sira, hamAd: h[1],
    });
  }
  return { eczaneler, atilan };
}

/** Harita sayfasındaki konum; sayfa başka eczaneninse null. */
export function haritaOku(html, hamAd) {
  const ad = html.match(/var pharmacyName = '((?:[^'\\]|\\.)*)'/)?.[1];
  if (ad === undefined || metin(ad.replace(/\\(.)/g, '$1')) !== hamAd) return null;
  const sayi = (degisken) => html.match(new RegExp(`var ${degisken} = parseFloat\\(["']?([-\\d.]+)`))?.[1];
  const k = konum(sayi('latti'), sayi('longi'));
  return k.enlem === null ? null : k;
}

/** e-Nabız'da bulunmayan konum harita sayfasından alınır. Aynı eczane haftalar sonra yine nöbetçi olur; konumu bir kez sorulur. Taşınırsa adresi, dolayısıyla anahtarı değişir. */
export const konumAnahtari = (e) => [e.il, e.ilce, e.ad, e.adres].join('|');

async function gunuCek(oturum, il, gun, { bekle, konumlar, esi }) {
  const form = await oturum(SAYFA);
  const tarih = [...form.govde.matchAll(/name="nobetTarihi"[^>]*value="([^"]+)"/g)][gun]?.[1];
  if (!tarih) throw new Error('e-Devlet sayfası değişmiş: tarih yok');
  const plaka = String(il.plaka);
  await bekle(ADIM_ARASI);
  let sonuc = await oturum(`${SAYFA}?submit`, {
    'ilkod-address-il': plaka, 'ilkod-address-ilce': '', 'ilkod-full': '', ilkod: plaka,
    nobetTarihi: tarih, token: bul(form.govde, /name="token" value="([^"]+)"/, 'token'), btn: 'Sorgula',
  });
  if (sonuc.govde.includes('asyncRequired')) {
    const veri = {
      ajax: '1', asyncQueue: '',
      token: bul(sonuc.govde, /data-token="([^"]+)"/, 'kuyruk anahtarı'),
      redirectURL: bul(sonuc.govde, /var redirectURL = '([^']*)'/, 'kuyruk dönüşü'),
    };
    const kuyruk = new URL(bul(sonuc.govde, /var URL = '([^']+)'/, 'kuyruk adresi'), SAYFA).href;
    for (let i = 1; ; i++) {
      await bekle(KUYRUK_ARASI);
      if (JSON.parse((await oturum(kuyruk, veri)).govde).requestStatus === 'FINISHED') break;
      if (i === KUYRUK_DENEME) throw new Error('e-Devlet kuyruğu bitmedi');
    }
    sonuc = await oturum(sonuc.url);
  }
  const { eczaneler, atilan } = tabloOku(sonuc.govde, il.kod);
  // Sütunlar kaymışsa telefonlar kaybolur; yanlış bilgi yayımlamaktansa kaynak bozuk sayılır.
  const telsiz = eczaneler.filter((e) => e.tel === null).length;
  if (telsiz >= 5 && telsiz > eczaneler.length / 2) throw new Error('e-Devlet sayfası değişmiş: telefonlar yok');
  for (const e of eczaneler) {
    const anahtar = konumAnahtari(e);
    const es = esi(e);
    if (es?.enlem) konumlar[anahtar] = [es.enlem, es.boylam];
    else if (!konumlar[anahtar] && e.sira !== undefined) {
      await bekle(ADIM_ARASI);
      const k = haritaOku((await oturum(`${SAYFA}?harita=Goster&index=${e.sira}`)).govde, e.hamAd);
      if (k) konumlar[anahtar] = [k.enlem, k.boylam];
    }
    [e.enlem, e.boylam] = konumlar[anahtar] ?? [null, null];
    delete e.sira;
    delete e.hamAd;
  }
  return { eczaneler, atilan };
}

/** Bir ilin bugünkü, istenirse yarınki listesi. Bulunan konumlar `konumlar`a eklenir. */
export async function edevletCek(il, { fetch, bekle, konumlar, yarin, esi }) {
  const oturum = iste(fetch);
  const bugun = await gunuCek(oturum, il, 0, { bekle, konumlar, esi });
  if (!yarin || bugun.eczaneler.length === 0) return { ...bugun, yarin: [] };
  await bekle(ADIM_ARASI);
  return { ...bugun, yarin: (await gunuCek(oturum, il, 1, { bekle, konumlar, esi })).eczaneler };
}
