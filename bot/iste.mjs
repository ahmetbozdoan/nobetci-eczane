/** Kaynak botu istemiyor: çalışma durur, aşma denenmez. */
export class EngelHatasi extends Error {}

/** Çerezleri tutan tek oturum. `veri` verilirse form olarak gönderilir. Yalnız aynı sitedeki yönlendirme izlenir. */
export function iste(fetch) {
  const cerezler = new Map();
  return async (adres, veri) => {
    let url = adres;
    let govde = veri && new URLSearchParams(veri);
    for (let adim = 0; adim < 5; adim++) {
      const yanit = await fetch(url, {
        method: govde ? 'POST' : 'GET',
        body: govde,
        headers: {
          'User-Agent': 'NobetciEczaneBot/1.0',
          ...(cerezler.size && { Cookie: [...cerezler].map(([a, d]) => `${a}=${d}`).join('; ') }),
        },
        redirect: 'manual',
        signal: AbortSignal.timeout(30_000),
      });
      for (const c of yanit.headers.getSetCookie()) {
        const [, ad, deger] = c.match(/^([^=;]+)=([^;]*)/) ?? [];
        if (ad) cerezler.set(ad, deger);
      }
      const metin = await yanit.text();
      if (yanit.status === 403 || yanit.status === 429 || metin.includes('challenges.cloudflare.com')) {
        throw new EngelHatasi(`HTTP ${yanit.status}`);
      }
      if (yanit.status === 200) return { govde: metin, url };
      const yer = yanit.status >= 300 && yanit.status < 400 && yanit.headers.get('location');
      const yeni = yer && new URL(yer, url);
      if (!yeni || yeni.origin !== new URL(url).origin) throw new Error(`HTTP ${yanit.status}`);
      url = yeni.href;
      govde = undefined;
    }
    throw new Error('yönlendirme bitmiyor');
  };
}
