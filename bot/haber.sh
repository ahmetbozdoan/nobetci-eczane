#!/usr/bin/env bash
# Kullanım: bash bot/haber.sh sorun [ayrıntı dosyası] | duzeldi
# Sorunda depo sahibine atanan bir GitHub kaydı açar, GitHub bunu e-postayla bildirir.
# Kayıt zaten açıksa yalnız yeni bir neden çıkınca altına yazar, aynı sorun için her gün e-posta gitmez.
# Bot düzelince kaydı kapatır.
# Gerekli ortam değişkenleri: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_REPOSITORY_OWNER, CALISMA
set -euo pipefail

baslik='Nöbetçi eczane listesi güncellenemedi'
# --author kullanılmaz: GitHub araması yeni açılan kaydı dakikalarca bulmuyor.
acik=$(gh issue list -R "$GITHUB_REPOSITORY" --state open --json number,title,author \
  --jq "[.[] | select(.title == \"$baslik\" and .author.login == \"app/github-actions\")][0].number // empty")

case ${1:?sorun ya da duzeldi} in
  sorun)
    neden=$([ -s "${2:-}" ] && cat "$2" || echo 'Ayrıntı çalışma kaydında.')
    metin=$(printf 'Bot sorunla karşılaştı:\n\n%s\n\nÇalışma kaydı: %s' "$neden" "$CALISMA")
    if [ -n "$acik" ]; then
      son=$(gh issue view "$acik" -R "$GITHUB_REPOSITORY" --json body,comments --jq '[.body, .comments[].body] | last')
      # Çalışma bağlantısı her seferinde değişir, karşılaştırmaya girmez.
      if [ "${son%Çalışma kaydı:*}" = "${metin%Çalışma kaydı:*}" ]; then
        echo 'aynı sorun, daha önce bildirildi'
        exit 0
      fi
      gh issue comment "$acik" -R "$GITHUB_REPOSITORY" --body "$metin"
    else
      gh issue create -R "$GITHUB_REPOSITORY" --title "$baslik" --body "$metin" --assignee "$GITHUB_REPOSITORY_OWNER"
    fi ;;
  duzeldi)
    if [ -n "$acik" ]; then
      gh issue close "$acik" -R "$GITHUB_REPOSITORY" --comment "Düzeldi, liste yeniden güncelleniyor. Çalışma kaydı: $CALISMA"
    fi ;;
  *) echo 'sorun ya da duzeldi yazılmalı' >&2; exit 2 ;;
esac
