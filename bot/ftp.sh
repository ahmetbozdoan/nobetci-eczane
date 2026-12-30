# bot/yayinla.sh ve bot/durum.sh içine alınır.
: "${FTP_SUNUCU:?tanımlı değil}" "${FTP_KULLANICI:?tanımlı değil}" "${FTP_SIFRE:?tanımlı değil}"
api=${API_ADRES:-https://pofitostudio.com/api/nobet}

# Şifre komut satırında görünmesin diye curl ayarı standart girdiden verilir.
kimlik=$FTP_KULLANICI:$FTP_SIFRE
kimlik=${kimlik//\\/\\\\}
kimlik=${kimlik//\"/\\\"}

ftp() {
  local kod deneme
  for deneme in 1 2 3; do
    kod=0
    printf 'user = "%s"\n' "$kimlik" |
      curl -K - --silent --show-error --ssl-reqd --ftp-method nocwd \
        --connect-timeout 20 --max-time 120 "$@" || kod=$?
    # Yalnız kopan bağlantı yeniden denenir. Yanlış şifreyle ısrar sunucunun hesabı kilitlemesine yol açar.
    case $kod in
      7|28|35|52|55|56) [ "$deneme" -eq 3 ] || sleep "$((deneme * 5))" ;;
      *) return "$kod" ;;
    esac
  done
  return "$kod"
}

# iste <çıktı dosyası> <adres> [anahtarla]: HTTP kodunu yazar.
iste() {
  { [ -z "${3:-}" ] || printf 'header = "X-Nobet-Anahtar: %s"\n' "$API_ANAHTAR"; } |
    curl -K - --silent --show-error --max-time 60 --retry 3 -A 'NobetciEczaneBot/1.0' \
      -o "$1" -w '%{http_code}' "$2"
}

# koy <dosya> <klasör> <ad> <.htaccess dosyası>
# Önce erişim kuralı yüklenir. Dışarıdan istek 403 almıyorsa dosya hiç yüklenmez.
# Dosya yan adla yüklenip adı değiştirilir; kimse yarım dosya okumaz.
koy() {
  local kod
  # "*" işareti: klasör zaten varsa hata sayılmaz.
  ftp -Q "*MKD $2" -T "$4" "ftp://$FTP_SUNUCU/$2/.htaccess"
  kod=$(iste /dev/null "$api/$2/$3")
  if [ "$kod" != 403 ]; then
    echo "$2/$3 dışarıdan 403 almalıydı, $kod aldı; dosya yüklenmedi" >&2
    return 1
  fi
  ftp -T "$1" -Q "-RNFR $2/$3.yeni" -Q "-RNTO $2/$3" "ftp://$FTP_SUNUCU/$2/$3.yeni"
}
