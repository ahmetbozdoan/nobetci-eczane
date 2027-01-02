import fs from 'node:fs';
import path from 'node:path';
import { setTimeout as bekle } from 'node:timers/promises';
import { ILLER } from './iller.mjs';
import { konumuSina } from './konum.mjs';
import { denetle, birlestir, nobetGunu, gunSayisi, ilceEksik } from './denetle.mjs';
import { cekIl } from './cek.mjs';

const ISTEK_ARASI = 3000;
// İş akışının 65 dakikalık sınırından önce durup toplananı kaydetmek için. Olağan çalışma çok daha kısadır;
// uzayan, konumu henüz bilinmeyen eczanelerin tek tek sorulduğu ilk haftalardır.
const SURE_SINIRI = 50 * 60_000;
const KAYNAK_SAYISI = 3;
const BOS_IL = { guncellendi: null, sayilar: [], ustUsteRet: 0, sonRet: null, azSayi: null, eczaneler: [] };

/** Makinenin saat diliminden bağımsız Türkiye saati: 2026-12-29T17:30:00+03:00 */
const turkiye = (an) => `${new Date(an.getTime() + 3 * 3600_000).toISOString().slice(0, 19)}+03:00`;

const acikIller = (iller) => iller.filter((i) => i.kaynak !== 'yok').map((i) => i.kod);

/**
 * Son zamanlı çalışmadan (09:00 ya da 17:00 sonrası) beri yenilenmemiş ya da nöbet günü eskimiş iller.
 * Kaynak 09:00'dan önce yenilenmez: geceye kalan çalışmada dün 09:00'dan sonra alınan liste yeterlidir.
 */
export function eksikIller(durum, iller, simdi) {
  const saat = turkiye(simdi).slice(11, 13);
  const bugun = turkiye(saat < '09' ? new Date(simdi.getTime() - 24 * 3600_000) : simdi).slice(0, 10);
  const esik = Date.parse(`${bugun}T${saat < '17' ? '09' : '17'}:00:00+03:00`);
  return acikIller(iller).filter((kod) => {
    const il = durum.iller[kod];
    if (!il?.guncellendi || Date.parse(il.guncellendi) < esik) return true;
    return !il.eczaneler.some((e) => nobetGunu(e) >= bugun);
  });
}

export async function calistir({ mod, durum, iller, cek, bekle, simdi }) {
  const acik = new Set(acikIller(iller));
  const ilceSayisi = Object.fromEntries(iller.map((i) => [i.kod, i.ilceSayisi]));
  const yeni = {
    // Kapatılan ilin eski kaydı kalırsa sağlık denetimi onun için boşuna uyarır.
    // Önceden saklanmış eksik liste de boşaltılır: yayımlanmaz, il yeniden istenir.
    iller: Object.fromEntries(Object.entries(durum.iller).filter(([kod]) => acik.has(kod))
      .map(([kod, il]) => [kod, ilceEksik(il.eczaneler, ilceSayisi[kod]) ? { ...il, eczaneler: [] } : il])),
    konumlar: { ...durum.konumlar },
    telefonlar: { ...durum.telefonlar },
  };
  const ozet = { denenen: 0, kabul: [], ret: [], engellendi: false, sureDoldu: false };
  const basla = simdi().getTime();
  // Yarının listesi akşam istenir: sabahki çalışma onu zaten "bugün" olarak alır.
  const yarin = turkiye(simdi()).slice(11, 13) >= '17';
  const kodlar = mod === 'eksik' ? eksikIller(yeni, iller, simdi()) : acikIller(iller);

  const engelli = new Set();
  for (const kod of kodlar) {
    if (simdi().getTime() - basla > SURE_SINIRI) {
      ozet.sureDoldu = true;
      break;
    }
    if (ozet.denenen > 0) await bekle(ISTEK_ARASI);
    ozet.denenen++;
    const onceki = yeni.iller[kod] ?? BOS_IL;
    let sonuc = null;
    try {
      sonuc = await cek(iller.find((i) => i.kod === kod), { konumlar: yeni.konumlar, telefonlar: yeni.telefonlar, yarin, engelli });
    } catch {
      // Ret nedeni aşağıda "ag" olarak yazılır.
    }
    ozet.engellendi = engelli.size > 0;
    if (engelli.size === KAYNAK_SAYISI) break;
    const an = simdi();
    const { kabul, neden } = sonuc ? denetle(sonuc, onceki, an, ilceSayisi[kod]) : { kabul: false, neden: 'ag' };
    const sayi = gunSayisi(sonuc?.eczaneler ?? []);
    if (kabul) {
      const yarinki = ilceEksik(sonuc.yarin, ilceSayisi[kod]) ? [] : sonuc.yarin;
      ozet.kabul.push(kod);
      yeni.iller[kod] = {
        guncellendi: turkiye(an),
        sayilar: [...onceki.sayilar, sayi].slice(-7),
        ustUsteRet: 0,
        sonRet: null,
        azSayi: null,
        eczaneler: birlestir(onceki.eczaneler, [...sonuc.eczaneler, ...yarinki].map(konumuSina), an),
      };
    } else {
      ozet.ret.push({ kod, neden });
      yeni.iller[kod] = {
        ...onceki,
        ustUsteRet: onceki.ustUsteRet + 1,
        sonRet: { neden, sayi },
        azSayi: neden === 'az' ? sayi : onceki.azSayi,
      };
    }
  }
  return { durum: yeni, ozet };
}

/** Uygulama araçla uzaklığı buradan sorar. Boş yazılırsa özellik uygulama güncellenmeden kapanır. */
const YOL_SERVISI = 'https://routing.openstreetmap.de/routed-car';

export function apiUret(durum, iller, simdi) {
  return {
    olusturuldu: turkiye(simdi),
    yolServisi: YOL_SERVISI,
    iller: iller.map(({ kod, ad, kaynak }) => ({
      kod, ad, durum: kaynak === 'yok' ? 'yok' : 'var', guncellendi: durum.iller[kod]?.guncellendi ?? null,
    })),
    eczaneler: acikIller(iller)
      .flatMap((kod) => durum.iller[kod]?.eczaneler ?? [])
      .filter((e) => Date.parse(e.bitis) > simdi.getTime()),
  };
}

/** Dosya yoksa ilk çalışmadır; bozuksa geçmişi sessizce silmemek için hata verir. */
export function durumOku(klasor) {
  const dosya = path.join(klasor, 'durum.json');
  return fs.existsSync(dosya) ? JSON.parse(fs.readFileSync(dosya, 'utf8')) : { iller: {} };
}

function yaz(klasor, ad, veri, girinti) {
  const hedef = path.join(klasor, ad);
  fs.writeFileSync(`${hedef}.yeni`, JSON.stringify(veri, null, girinti));
  fs.renameSync(`${hedef}.yeni`, hedef);
}

if (import.meta.main) {
  const [mod, klasor] = process.argv.slice(2);
  if (!['tam', 'eksik'].includes(mod) || !klasor) {
    console.error('Kullanım: node bot/calistir.mjs <tam|eksik> <klasör>');
    process.exit(2);
  }
  fs.mkdirSync(klasor, { recursive: true });
  const { durum, ozet } = await calistir({
    mod, durum: durumOku(klasor), iller: ILLER, bekle, simdi: () => new Date(),
    cek: (il, ek) => cekIl(il, { fetch, bekle, simdi: () => new Date(), ...ek }),
  });
  const api = apiUret(durum, ILLER, new Date());
  yaz(klasor, 'durum.json', durum, 1);
  yaz(klasor, 'tum.json', api);
  yaz(klasor, 'ozet.json', { mod, bitti: api.olusturuldu, eczane: api.eczaneler.length, ...ozet }, 1);
  console.log(`${mod}: ${ozet.denenen} il denendi, ${ozet.kabul.length} kabul, ${ozet.ret.length} ret, `
    + `${api.eczaneler.length} eczane${ozet.engellendi ? ', ENGELLENDİ' : ''}${ozet.sureDoldu ? ', SÜRE DOLDU' : ''}`);
}
