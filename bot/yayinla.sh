#!/usr/bin/env bash
# Kullanım: bash bot/yayinla.sh <klasör>
# <klasör>/tum.json dosyasını FTPS ile sunucudaki v1/ klasörüne koyar.
# Gerekli ortam değişkenleri: FTP_SUNUCU, FTP_KULLANICI, FTP_SIFRE, API_ANAHTAR
set -euo pipefail

klasor=${1:?klasör verilmedi}
: "${FTP_SUNUCU:?tanımlı değil}" "${FTP_KULLANICI:?tanımlı değil}" "${FTP_SIFRE:?tanımlı değil}" "${API_ANAHTAR:?tanımlı değil}"
adres=${API_ADRES:-https://pofitostudio.com/api/nobet/v1}/tum.json
burasi=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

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

# Şifre ve anahtar komut satırında görünmesin diye curl ayarı standart girdiden verilir.
kimlik=$FTP_KULLANICI:$FTP_SIFRE
kimlik=${kimlik//\\/\\\\}
kimlik=${kimlik//\"/\\\"}

ftp() {
  printf 'user = "%s"\n' "$kimlik" |
    curl -K - --silent --show-error --ssl-reqd --ftp-method nocwd \
      --connect-timeout 20 --max-time 120 --retry 3 "$@"
}

# HTTP kodunu yazar; ikinci değer doluysa anahtarı gönderir.
iste() {
  { [ -z "${2:-}" ] || printf 'header = "X-Nobet-Anahtar: %s"\n' "$API_ANAHTAR"; } |
    curl -K - --silent --show-error --max-time 60 --retry 3 -A 'NobetciEczaneBot/1.0' \
      -o "$1" -w '%{http_code}' "$adres"
}

# Bash'in içinde değiştirilir; anahtar başka bir programın komut satırına geçmez.
kural=$(<"$burasi/api.htaccess")
printf '%s\n' "${kural//@ANAHTAR@/$API_ANAHTAR}" > "$gecici/htaccess"

# "*" işareti: klasör zaten varsa hata sayılmaz.
ftp -Q '*MKD v1' -T "$gecici/htaccess" "ftp://$FTP_SUNUCU/v1/.htaccess"

# Kural çalışmıyorsa liste hiç yüklenmez.
kod=$(iste "$gecici/yanit")
if [ "$kod" != 403 ]; then
  echo "anahtarsız istek 403 almalıydı, $kod aldı; liste yüklenmedi" >&2
  exit 1
fi

# Önce yan ada yüklenir, sonra adı değiştirilir; telefon yarım dosya indirmez.
ftp -T "$klasor/tum.json" -Q '-RNFR v1/tum.json.yeni' -Q '-RNTO v1/tum.json' \
  "ftp://$FTP_SUNUCU/v1/tum.json.yeni"

kod=$(iste "$gecici/yanit" anahtarla)
if [ "$kod" != 200 ] || ! cmp -s "$gecici/yanit" "$klasor/tum.json"; then
  echo "yüklendi ama anahtarla okunan liste farklı (HTTP $kod)" >&2
  exit 1
fi

echo "yayınlandı: v1/tum.json"
