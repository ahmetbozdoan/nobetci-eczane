#!/usr/bin/env bash
# Xcode'un derleme adımı: anahtarsız yayın derlemesi liste indiremez, bu yüzden durdurulur.
set -euo pipefail
[ "${CONFIGURATION:-}" = "Release" ] || exit 0
if ! grep -Eq '^let NOBET_ANAHTAR = ".+"$' "$SRCROOT/Uretilen/Anahtar.swift" 2>/dev/null; then
  echo "error: API anahtarı yok. Yayın derlemesinden önce NOBET_API_ANAHTAR değişkeniyle araclar/anahtar-yaz.sh çalıştırılmalı (GitHub'da API_ANAHTAR sırrı)."
  exit 1
fi
