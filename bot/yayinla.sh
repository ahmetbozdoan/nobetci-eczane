#!/usr/bin/env bash
# Kullanım: bash bot/yayinla.sh <klasör>
# <klasör>/tum.json dosyasını FTPS ile sunucudaki v1/ klasörüne koyar.
# Gerekli ortam değişkenleri: FTP_SUNUCU, FTP_KULLANICI, FTP_SIFRE, API_ANAHTAR
set -euo pipefail

klasor=${1:?klasör verilmedi}
: "${API_ANAHTAR:?tanımlı değil}"
burasi=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$burasi/ftp.sh"

if ! [[ $API_ANAHTAR =~ ^[A-Za-z0-9]{32,128}$ ]]; then
  echo "API_ANAHTAR 32-128 harf ya da rakam olmalı" >&2
  exit 1
fi

# Bozuk ya da boş liste yayındaki sağlam listenin yerine geçmesin.
node -e '
  const l = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
  if (!Array.isArray(l.eczaneler) || l.eczaneler.length === 0) throw new Error("eczane listesi boş");
' "$klasor/tum.json"

gecici=$(mktemp -d)
trap 'rm -rf "$gecici"' EXIT

# Bash'in içinde değiştirilir; anahtar başka bir programın komut satırına geçmez.
kural=$(<"$burasi/api.htaccess")
printf '%s\n' "${kural//@ANAHTAR@/$API_ANAHTAR}" > "$gecici/htaccess"

koy "$klasor/tum.json" v1 tum.json "$gecici/htaccess"

kod=$(iste "$gecici/yanit" "$api/v1/tum.json" anahtarla)
if [ "$kod" != 200 ] || ! cmp -s "$gecici/yanit" "$klasor/tum.json"; then
  echo "yüklendi ama anahtarla okunan liste farklı (HTTP $kod)" >&2
  exit 1
fi

echo "yayınlandı: v1/tum.json"
