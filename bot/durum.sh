#!/usr/bin/env bash
# Kullanım: bash bot/durum.sh al|koy <klasör>
# Botun hafızası (durum.json) sunucudaki durum/ klasöründe durur. Depo herkese açık, eczane kaydı oraya yazılmaz.
# Gerekli ortam değişkenleri: FTP_SUNUCU, FTP_KULLANICI, FTP_SIFRE
set -euo pipefail

islem=${1:?al ya da koy}
dosya=${2:?klasör verilmedi}/durum.json
. "$(dirname "${BASH_SOURCE[0]}")/ftp.sh"

denetle() { node -e 'if (!JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).iller) throw new Error("iller yok")' "$1"; }

gecici=$(mktemp -d)
trap 'rm -rf "$gecici"' EXIT

case $islem in
  al)
    kod=0
    ftp -o "$gecici/durum.json" "ftp://$FTP_SUNUCU/durum/durum.json" || kod=$?
    # 78: dosya yok, yani ilk çalışma. Başka hata ağ sorunudur, geçmişi sıfırlamadan durmalı.
    if [ "$kod" -eq 78 ]; then
      echo 'sunucuda kayıt yok, sıfırdan başlanıyor'
    elif [ "$kod" -ne 0 ]; then
      exit "$kod"
    else
      denetle "$gecici/durum.json"
      mkdir -p "$(dirname "$dosya")"
      mv "$gecici/durum.json" "$dosya"
      echo 'kayıt alındı'
    fi ;;
  koy)
    denetle "$dosya"
    printf 'RewriteEngine On\nRewriteRule ^ - [F]\n' > "$gecici/htaccess"
    koy "$dosya" durum durum.json "$gecici/htaccess"
    echo 'kayıt saklandı' ;;
  *) echo 'al ya da koy yazılmalı' >&2; exit 2 ;;
esac
