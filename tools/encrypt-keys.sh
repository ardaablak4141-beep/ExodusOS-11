#!/usr/bin/env bash
# İmza anahtarlarını parolayla şifreler (AES-256, PBKDF2 600.000 tur) ve parolanın doğru yazıldığını açarak doğrular.
# Çıktı: <hedef>/keys/*.enc.pem (gizli depo, USB vb. yerlere kopyalanabilir; parola olmadan işe yaramaz).
# Yedek anahtarın şifresiz hâli doğrulamadan sonra silinir (yalnızca ana anahtar kaybolursa şifreli yedekten açılır).
set -euo pipefail
OUT="${1:?Kullanım: $0 <hedef klasör>}"; KEYDIR="${EXODUS_KEYDIR:-$HOME/.config/exodusos/signing}"
mkdir -p "$OUT/keys"
for NAME in update-key update-key-backup; do
  K="$KEYDIR/$NAME.pem"; E="$OUT/keys/$NAME.enc.pem"
  [[ -f $K ]] || { echo "$NAME: şifresiz anahtar yok, atlandı"; continue; }
  echo; echo "=== $NAME ($( [[ $NAME == update-key ]] && echo 'ANA anahtar' || echo 'YEDEK anahtar: ana anahtardan FARKLI bir parola seçin'))"
  until openssl pkcs8 -topk8 -v2 aes-256-cbc -iter 600000 -in "$K" -out "$E.part"; do echo "Tekrar deneyin."; done
  echo "Doğrulama: aynı parolayı bir kez daha yazın."
  until [[ "$(openssl pkey -in "$E.part" -pubout 2>/dev/null)" == "$(openssl pkey -in "$K" -pubout)" ]]; do echo "Parola tutmadı, tekrar yazın."; done
  mv "$E.part" "$E"; echo "✓ $NAME şifrelendi ve doğrulandı: $E"
  [[ $NAME == update-key-backup ]] && { shred -u "$K"; echo "  (yedek anahtarın şifresiz hâli silindi)"; }
done
echo; echo "Bitti. Parolaları dosyalardan AYRI bir yerde saklayın (parola yöneticisi ya da kâğıt)."
