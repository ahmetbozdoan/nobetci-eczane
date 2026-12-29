const KAYNAK = 'https://nobetcieczane.org/';

/** Kaynak botu istemiyor: çalışma durur, aşma denenmez. */
export class EngelHatasi extends Error {}

async function dene(kod, fetch) {
  const yanit = await fetch(KAYNAK + kod, {
    headers: { 'User-Agent': 'NobetciEczaneBot/1.0', Accept: 'text/html' },
    // Yönlendirme başka ilin sayfasına götürebilir; hata sayılır.
    redirect: 'manual',
    signal: AbortSignal.timeout(30_000),
  });
  const govde = await yanit.text();
  const dogrulama = govde.includes('challenges.cloudflare.com') && !govde.includes('ld+json');
  if (yanit.status === 403 || yanit.status === 429 || dogrulama) throw new EngelHatasi(`${kod}: HTTP ${yanit.status}`);
  if (yanit.status !== 200) throw new Error(`${kod}: HTTP ${yanit.status}`);
  return govde;
}

export async function cekIl(kod, { fetch, bekle }) {
  try {
    return await dene(kod, fetch);
  } catch (hata) {
    if (hata instanceof EngelHatasi) throw hata;
    await bekle(10_000);
    return dene(kod, fetch);
  }
}
