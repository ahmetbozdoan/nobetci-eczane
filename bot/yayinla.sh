#!/usr/bin/env bash
# Kullanım: bash bot/yayinla.sh <klasör>
# <klasör>/tum.json dosyasını FTPS ile sunucudaki v1/ klasörüne koyar.
# Gerekli ortam değişkenleri: FTP_SUNUCU, FTP_KULLANICI, FTP_SIFRE
set -euo pipefail

klasor=${1:?klasör verilmedi}
: "${FTP_SUNUCU:?tanımlı değil}" "${FTP_KULLANICI:?tanımlı değil}" "${FTP_SIFRE:?tanımlı değil}"
burasi=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# Bozuk ya da boş liste yayındaki sağlam listenin yerine geçmesin.
node -e '
  const l = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
  if (!Array.isArray(l.eczaneler) || l.eczaneler.length === 0) throw new Error("eczane listesi boş");
' "$klasor/tum.json"

# Şifre komut satırında ya da diskte görünmesin diye curl ayarı standart girdiden verilir.
kimlik=$FTP_KULLANICI:$FTP_SIFRE
kimlik=${kimlik//\\/\\\\}
kimlik=${kimlik//\"/\\\"}

ftp() {
  printf 'user = "%s"\n' "$kimlik" |
    curl -K - --silent --show-error --ssl-reqd --ftp-method nocwd \
      --connect-timeout 20 --max-time 120 --retry 3 "$@"
}

# "*" işareti: klasör zaten varsa hata sayılmaz.
ftp -Q '*MKD v1' -T "$burasi/api.htaccess" "ftp://$FTP_SUNUCU/v1/.htaccess"

# Önce yan ada yüklenir, sonra adı değiştirilir; telefon yarım dosya indirmez.
ftp -T "$klasor/tum.json" -Q '-RNFR v1/tum.json.yeni' -Q '-RNTO v1/tum.json' \
  "ftp://$FTP_SUNUCU/v1/tum.json.yeni"

echo "yayınlandı: v1/tum.json"
