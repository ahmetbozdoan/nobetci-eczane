# Nöbetçi Eczane

Reklamsız, ücretsiz nöbetçi eczane uygulaması. Şu an yalnızca veriyi toplayan bot var.

- Tasarım: `docs/superpowers/specs/2026-12-29-nobetci-eczane-design.md`
- Bot planı: `docs/superpowers/plans/2026-12-29-nobet-botu.md`

## Bot

81 il ve KKTC sayfasını nobetcieczane.org'dan okur, denetler ve tek JSON dosyası üretir. npm bağımlılığı yok, Node.js 24 yeter.

```
npm test
node bot/calistir.mjs tam veri     # 82 sayfa, istekler arası 3 saniye
node bot/calistir.mjs eksik veri   # yalnız yenilenmemiş iller
node bot/saglik.mjs veri           # sorun varsa yazar, 1 ile çıkar
```

| Dosya | İçerik |
|---|---|
| `tum.json` | Uygulamanın okuyacağı çıktı |
| `durum.json` | Botun hafızası: son geçerli kayıtlar, son 7 sayı, ret geçmişi |
| `ozet.json` | Son çalışmanın sonucu |

`.github/workflows/nobet.yml` botu her gün Türkiye saatiyle 09:15 ve 17:30'da tam, 10:15 ve 19:30'da eksik iller için
çalıştırır. Sonuç `veri` dalına yazılır. Sorun olursa `bot/haber.sh` depo
sahibine atanan bir kayıt açar, GitHub bunu e-postayla bildirir; bot düzelince kayıt kapanır.

`bot/yayinla.sh`, `tum.json` dosyasını FTPS ile `pofitostudio.com/api/nobet/v1/` klasörüne koyar. İş akışındaki adım,
`YAYIN` depo değişkeni `acik` olana kadar atlanır. Gizli değerler: `FTP_KULLANICI`, `FTP_SIFRE`,
`API_ANAHTAR` (isteklerde `X-Nobet-Anahtar` başlığı; anahtarsız istek 403 alır). Depo değişkeni: `FTP_SUNUCU`.
