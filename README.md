# Nöbetçi Eczane

Reklamsız, ücretsiz nöbetçi eczane uygulaması. Şu an yalnızca veriyi toplayan bot var.

- Tasarım: `docs/superpowers/specs/2026-12-29-nobetci-eczane-design.md`
- Bot planı: `docs/superpowers/plans/2026-12-29-nobet-botu.md`

## Bot

Listeyi iki resmî kaynaktan okur: e-Nabız (konumları verir) ve e-Devlet'teki TİTCK sorgusu (telefonları verir).
İkisini birleştirir, denetler ve tek JSON dosyası üretir. İkisinin vermediği 7 il ve KKTC ile o gün boş ya da eksik verdikleri iller
`nobetcieczane.org` sitesinden tamamlanır (`bot/yedek.mjs`). npm bağımlılığı yok, Node.js 24 yeter.

```
npm test
node bot/calistir.mjs tam veri     # 81 il ve KKTC
node bot/calistir.mjs eksik veri   # yalnız yenilenmemiş iller
node bot/saglik.mjs veri           # sorun varsa yazar, 1 ile çıkar
```

| Dosya | İçerik |
|---|---|
| `tum.json` | Uygulamanın okuyacağı çıktı |
| `durum.json` | Botun hafızası: son geçerli kayıtlar, son 7 sayı, ret geçmişi |
| `ozet.json` | Son çalışmanın sonucu |

`.github/workflows/nobet.yml` botu her gün Türkiye saatiyle 09:07-13:07 arası beş, 17:37-19:37 arası üç kez, yalnız eksik iller için
çalıştırır. Siteden toplama başlamadan bağlantı koparsa çalışma başka bir makinede en çok iki kez
yeniden denenir. Yine olmazsa ya da bir ilin listesi alınamıyorsa `bot/haber.sh` depo sahibine atanan bir kayıt açar, GitHub bunu e-postayla bildirir; bot düzelince
kayıt kapanır.

Bu depo herkese açıktır, **eczane listesi buraya yazılmaz.** Liste ve botun hafızası FTPS ile `pofitostudio.com/api/nobet/`
altına konur: `v1/tum.json` (`bot/yayinla.sh`, yalnız `X-Nobet-Anahtar` başlığıyla okunur) ve `durum/durum.json`
(`bot/durum.sh`, dışarıya kapalı). `ozet` dalında yalnızca sayılar ve il kodları vardır.

Gizli değerler: `FTP_SUNUCU`, `FTP_KULLANICI`, `FTP_SIFRE`, `API_ANAHTAR`. Depo değişkeni: `YAYIN` (`acik` ise yayımlar).
