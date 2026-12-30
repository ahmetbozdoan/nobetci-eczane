#!/usr/bin/env bash
# API anahtarını NOBET_API_ANAHTAR ortam değişkeninden Uretilen/Anahtar.swift dosyasına yazar.
# Dosya git'e girmez. Anahtar ekrana hiç yazılmaz. Boş anahtarla yalnız deneme (Debug) derlemesi yapılabilir.
set -euo pipefail
cd "$(dirname "$0")/.."
anahtar="${NOBET_API_ANAHTAR:-}"
if [ -n "$anahtar" ] && ! printf '%s' "$anahtar" | LC_ALL=C grep -Eqx '[A-Za-z0-9._~+/=-]+'; then
  echo "error: NOBET_API_ANAHTAR beklenmeyen bir karakter içeriyor." >&2
  exit 1
fi
mkdir -p Uretilen
printf '// Üretilen dosya, git'"'"'e girmez. Bkz. araclar/anahtar-yaz.sh\nlet NOBET_ANAHTAR = "%s"\n' "$anahtar" > Uretilen/Anahtar.swift
if [ -n "$anahtar" ]; then echo "Anahtar yazıldı."; else echo "Anahtar boş: yalnız Debug derlenebilir."; fi
