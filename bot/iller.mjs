// Uygulamanın il kodları: 81 il ve KKTC.
const ADLAR = `
adana:Adana adiyaman:Adıyaman afyonkarahisar:Afyonkarahisar agri:Ağrı aksaray:Aksaray amasya:Amasya
ankara:Ankara antalya:Antalya ardahan:Ardahan artvin:Artvin aydin:Aydın balikesir:Balıkesir bartin:Bartın
batman:Batman bayburt:Bayburt bilecik:Bilecik bingol:Bingöl bitlis:Bitlis bolu:Bolu burdur:Burdur bursa:Bursa
canakkale:Çanakkale cankiri:Çankırı corum:Çorum denizli:Denizli diyarbakir:Diyarbakır duzce:Düzce edirne:Edirne
elazig:Elazığ erzincan:Erzincan erzurum:Erzurum eskisehir:Eskişehir gaziantep:Gaziantep giresun:Giresun
gumushane:Gümüşhane hakkari:Hakkâri hatay:Hatay igdir:Iğdır isparta:Isparta istanbul:İstanbul izmir:İzmir
kahramanmaras:Kahramanmaraş karabuk:Karabük karaman:Karaman kars:Kars kastamonu:Kastamonu kayseri:Kayseri
kilis:Kilis kirikkale:Kırıkkale kirklareli:Kırklareli kirsehir:Kırşehir kocaeli:Kocaeli konya:Konya
kutahya:Kütahya malatya:Malatya manisa:Manisa mardin:Mardin mersin:Mersin mugla:Muğla mus:Muş nevsehir:Nevşehir
nigde:Niğde ordu:Ordu osmaniye:Osmaniye rize:Rize sakarya:Sakarya samsun:Samsun sanliurfa:Şanlıurfa siirt:Siirt
sinop:Sinop sirnak:Şırnak sivas:Sivas tekirdag:Tekirdağ tokat:Tokat trabzon:Trabzon tunceli:Tunceli usak:Uşak
van:Van yalova:Yalova yozgat:Yozgat zonguldak:Zonguldak kktc:KKTC`;

// Plaka sırasıyla; e-Devlet ili plakasıyla sorar.
const PLAKALAR = `
adana adiyaman afyonkarahisar agri amasya ankara antalya artvin aydin balikesir bilecik bingol bitlis bolu
burdur bursa canakkale cankiri corum denizli diyarbakir edirne elazig erzincan erzurum eskisehir gaziantep
giresun gumushane hakkari hatay isparta mersin istanbul izmir kars kastamonu kayseri kirklareli kirsehir kocaeli
konya kutahya malatya manisa kahramanmaras mardin mugla mus nevsehir nigde ordu rize sakarya samsun siirt sinop
sivas tekirdag tokat trabzon tunceli sanliurfa usak van yozgat zonguldak aksaray bayburt karaman kirikkale
batman sirnak bartin ardahan igdir yalova karabuk kilis osmaniye duzce`.trim().split(/\s+/);

// e-Devlet'teki TİTCK sorgusu bu iller için "bulunamadı" diyor (1 Ocak 2027'de bütün iller denendi).
// Belediyesi de yayımlamıyorsa
// uygulama bu illerde listenin olmadığını söyler. e-Devlet vermeye başlarsa il buradan çıkarılır.
const LISTESIZ = new Set(`
artvin aydin bitlis burdur bursa edirne eskisehir hakkari istanbul kirsehir konya malatya mus
ordu rize sanliurfa van zonguldak batman sirnak bartin yalova kilis kktc`.trim().split(/\s+/));

// Listesini belediyesinin yayımladığı iller; kaynak adı il koduyla aynıdır.
const BELEDIYELER = new Set(['izmir', 'trabzon', 'kayseri', 'denizli']);

const kaynak = (kod) => {
  if (BELEDIYELER.has(kod)) return kod;
  return LISTESIZ.has(kod) ? 'yok' : 'edevlet';
};

export const ILLER = ADLAR.trim().split(/\s+/).map((satir) => {
  const [kod, ad] = satir.split(':');
  return { kod, ad, plaka: PLAKALAR.indexOf(kod) + 1, kaynak: kaynak(kod) };
});
