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

// 1 Ocak 2027'de bütün iller iki kaynakta da denendi. Bu iller e-Devlet'te boş, yalnız e-Nabız'da var.
const YALNIZ_ENABIZ = new Set(`
artvin aydin burdur bursa denizli edirne eskisehir istanbul izmir kayseri kirsehir konya ordu rize trabzon
sanliurfa batman sirnak bartin yalova`.trim().split(/\s+/));

// Bu iller iki kaynakta da boş. Uygulama bu illerde listenin olmadığını söyler. Kaynaklar vermeye başlarsa il buradan çıkarılır.
const LISTESIZ = new Set('bitlis hakkari malatya mus van zonguldak kilis kktc'.split(' '));

// Tam listede nöbet görünen ilçe sayısı (30 Aralık 2026, Niğde 2 Ocak 2027). Küçük ilçelerde nöbet tutulmayabildiği için
// ilin bütün ilçelerinden azdır. Yarısından azı gelirse liste eksik sayılır (denetle.mjs).
const ILCE_SAYILARI = Object.fromEntries(`
adana:15 adiyaman:6 afyonkarahisar:13 agri:8 aksaray:7 amasya:7 ankara:20 antalya:17 ardahan:4 artvin:9 aydin:17
balikesir:19 bartin:3 batman:5 bayburt:2 bilecik:6 bingol:4 bolu:6 burdur:6 bursa:17 canakkale:12 cankiri:12
corum:14 denizli:16 diyarbakir:16 duzce:8 edirne:9 elazig:6 erzincan:6 erzurum:17 eskisehir:9 gaziantep:8
giresun:13 gumushane:6 hatay:15 igdir:3 isparta:7 istanbul:39 izmir:28 kahramanmaras:11 karabuk:5 karaman:6
kars:7 kastamonu:20 kayseri:3 kirikkale:5 kirklareli:6 kirsehir:3 kocaeli:12 konya:21 kutahya:11 manisa:17
mardin:9 mersin:12 mugla:13 nevsehir:8 nigde:6 ordu:14 osmaniye:5 rize:5 sakarya:15 samsun:17 sanliurfa:13
siirt:6 sinop:7 sirnak:6 sivas:13 tekirdag:10 tokat:9 trabzon:15 tunceli:3 usak:6 yalova:4 yozgat:13`.trim().split(/\s+/).map((s) => s.split(':')).map(([kod, n]) => [kod, Number(n)]));

const kaynak = (kod) => {
  if (LISTESIZ.has(kod)) return 'yok';
  return YALNIZ_ENABIZ.has(kod) ? 'enabiz' : 'edevlet';
};

export const ILLER = ADLAR.trim().split(/\s+/).map((satir) => {
  const [kod, ad] = satir.split(':');
  return { kod, ad, plaka: PLAKALAR.indexOf(kod) + 1, kaynak: kaynak(kod), ilceSayisi: ILCE_SAYILARI[kod] };
});
