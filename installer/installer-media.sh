#!/usr/bin/env bash
# ExodusOS Kurulum sihirbazını kurulum ortamına (boot.wim) yerleştirir.
# build.sh tarafından "source" edilir; tek başına da çalışır:
#   installer/installer-media.sh <iso-klasörü> <sürüm-adı> <dil>
# Gerekli: wimlib-imagex, x86_64-w64-mingw32-gcc (sihirbazı derlemek için), python3 + Pillow

INSTALLER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXODUS_ROOT="$(cd "$INSTALLER_DIR/.." && pwd)"

# Windows kurulumu UEFI'de dosyaları UDF üzerinden okur; bu yüzden ISO9660+Joliet+UDF.
# install.esd 4 GB'ı aşabildiği için -allow-limited-size (UDF'de gerçek boyut tutulur).
make_iso() {  # make_iso <klasör> <çıktı.iso> <etiket> <efi-imajı>
  genisoimage -quiet -iso-level 3 -udf -allow-limited-size -J -joliet-long -D -N -relaxed-filenames \
    -V "$3" \
    -b boot/etfsboot.com -c boot/boot.cat -no-emul-boot -boot-load-size 8 \
    -eltorito-alt-boot -e "$4" -no-emul-boot \
    -o "$2" "$1"
}

build_installer_exe() {
  local exe="$INSTALLER_DIR/ExodusSetup.exe" src="$INSTALLER_DIR/exodus-setup.c" loc="$INSTALLER_DIR/locales.h"
  [[ ! -f "$loc" || "$INSTALLER_DIR/make-locales.py" -nt "$loc" ]] && { python3 "$INSTALLER_DIR/make-locales.py" || return 1; }
  if [[ ! -f "$exe" || "$src" -nt "$exe" || "$loc" -nt "$exe" ]]; then
    command -v x86_64-w64-mingw32-gcc >/dev/null || { echo "HATA: mingw-w64 yok: sudo apt install mingw-w64" >&2; return 1; }
    x86_64-w64-mingw32-gcc -O2 -Wall -municode -mwindows -static -o "$exe" "$src" \
      -lgdiplus -lgdi32 -lcomctl32 -lshlwapi || return 1
  fi
}

# install_exodus_setup <iso-klasörü> <sürüm adı, örn. "ExodusOS 11 Lite"> <dil, örn. tr-TR>
install_exodus_setup() {
  local iso="$1" edition="$2" lang="${3:-en-US}"
  local tmp; tmp="$(mktemp -d)"
  local B="$EXODUS_ROOT/branding"
  build_installer_exe || return 1

  mkdir -p "$tmp/ExodusOS"
  cp "$INSTALLER_DIR/ExodusSetup.exe" "$tmp/ExodusSetup.exe"
  BG="$B/installer-bg.jpg"; [[ -f "$BG" ]] || BG="$B/lockscreen.jpg"
  cp "$BG" "$tmp/ExodusOS/background.jpg"
  python3 - "$B/logo/exodus-logo.png" "$tmp/ExodusOS/logo.png" "$B/logo/exodus-mark.png" "$tmp/ExodusOS/mark.png" <<'EOF'
import sys
from PIL import Image
for src, dst, w in ((sys.argv[1], sys.argv[2], 900), (sys.argv[3], sys.argv[4], 220)):
    im = Image.open(src).convert("RGBA"); im.thumbnail((w, w), Image.LANCZOS); im.save(dst)
EOF
  printf '%s' "$edition" > "$tmp/ExodusOS/edition.txt"
  # İsteğe bağlı: OVERLAY_DIR içeriği kurulumdan sonra hedef diske kopyalanır (hızlı geliştirme)
  if [[ -n "${OVERLAY_DIR:-}" && -d "$OVERLAY_DIR" ]]; then cp -r "$OVERLAY_DIR" "$tmp/ExodusOS/overlay"; fi
  # Dil/bölge/klavye/saat dilimini kullanıcı sihirbazda seçer; imaj dili varsayılan olur
  cp "$INSTALLER_DIR/unattend-template.xml" "$tmp/ExodusOS/unattend-template.xml"
  printf '%s' "$lang" > "$tmp/ExodusOS/image-lang.txt"
  # Kurulum ortamı açılınca önce donanımı hazırla (wpeinit), sonra sihirbazı başlat
  printf '[LaunchApps]\r\n%%SYSTEMROOT%%\\System32\\wpeinit.exe\r\n%%SYSTEMROOT%%\\System32\\ExodusSetup.exe\r\n' > "$tmp/winpeshl.ini"

  local idx
  idx=$(wimlib-imagex info "$iso/sources/boot.wim" | awk -F': *' '/^Boot Index/{print $2}')
  idx="${idx:-1}"
  cat > "$tmp/update.txt" <<EOF
add "$tmp/ExodusSetup.exe" "/Windows/System32/ExodusSetup.exe"
add "$tmp/ExodusOS" "/Windows/System32/ExodusOS"
add "$tmp/winpeshl.ini" "/Windows/System32/winpeshl.ini"
add "$BG" "/Windows/System32/winpe.jpg"
EOF
  wimlib-imagex update "$iso/sources/boot.wim" "$idx" < "$tmp/update.txt" || return 1
  # Eski Windows Kurulumu yanıt dosyası artık kullanılmıyor
  rm -f "$iso/autounattend.xml"
  rm -rf "$tmp"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  install_exodus_setup "$@"
fi
