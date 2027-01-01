const KACIS = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };

/** HTML parçasından düz yazı. */
export function metin(deger) {
  if (typeof deger !== 'string') return '';
  return deger
    .replace(/<[^>]*>/g, ' ')
    .replace(/&(?:#(\d+)|#x([\da-f]+)|([a-z]+));/gi, (tam, on, onalti, ad) => {
      if (ad) return KACIS[ad.toLowerCase()] ?? tam;
      const kod = on ? Number(on) : parseInt(onalti, 16);
      return kod <= 0x10ffff ? String.fromCodePoint(kod) : tam;
    })
    .replace(/\s+/g, ' ')
    .trim();
}

/** Kaynaklar adları bütünüyle büyük yazıyor; karışık yazılmış metne dokunulmaz. */
export const basHarf = (s) => (/\p{Ll}/u.test(s) ? s : s.replace(/\p{L}+/gu, (k) => k[0] + k.slice(1).toLocaleLowerCase('tr')));

export const eczaneAdi = (ham) => {
  const ad = basHarf(metin(ham));
  return !ad || /eczane/i.test(ad) ? ad : `${ad} Eczanesi`;
};

/** +90 ve 10 hane; eksik ya da fazla haneli numara yanlış yeri aratır, yok sayılır. */
export function telefon(ham) {
  const rakam = String(ham ?? '').replace(/\D/g, '').replace(/^(?:0090|90(?=\d{10}$)|0)/, '');
  return /^[2-5]\d{9}$/.test(rakam) ? `+90${rakam}` : null;
}

/** Türkiye'yi içine alan kutunun dışındaki değer kaynak hatasıdır. */
export function konum(enlemHam, boylamHam) {
  const enlem = Number(enlemHam);
  const boylam = Number(boylamHam);
  const gecerli = enlem >= 34.5 && enlem <= 42.5 && boylam >= 25.5 && boylam <= 45;
  return gecerli ? { enlem, boylam } : { enlem: null, boylam: null };
}
