#!/usr/bin/env bash
# Hızlı geliştirme: mevcut bir ExodusOS ISO'sunun kurulum sihirbazını ve görsellerini
# install.esd'ye dokunmadan günceller (tam derleme ~25 dk, bu ~2 dk).
# Kullanım: tools/repack-iso.sh ExodusOS-11-Lite-v1.0.iso
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$HERE/installer/installer-media.sh"
ISO="$(realpath "$1")"
W="$HERE/work/repack"
rm -rf "$W"; mkdir -p "$W"
7z x -y -bso0 -bsp0 "$ISO" -o"$W"
rm -rf "$W/[BOOT]"
chmod -R u+w "$W"
NAME=$(wimlib-imagex info "$W/sources/install.esd" 1 | awk -F': *' '/^Display Name/{print $2}')
LANG_ID=$(wimlib-imagex info "$W/sources/install.esd" 1 | awk -F': *' '/^Languages/{print $2; exit}' | awk '{print $1}')
# Kurulan sisteme gidecek güncel dosyalar (install.esd'yi yeniden derlemeden)
OV="$HERE/work/overlay"; rm -rf "$OV"
mkdir -p "$OV/Windows/Setup/Scripts" "$OV/Program Files/ExodusOS" "$OV/Windows/Resources/Themes" \
         "$OV/Windows/Web/Wallpaper" "$OV/Windows/Web/Screen"
cp "$HERE/payload/lite.ps1" "$OV/Windows/Setup/Scripts/"
"$HERE/toolbox-launcher/build.sh"
"$HERE/memory-opt/build.sh"
python3 "$HERE/tools/make-strings.py" >/dev/null
python3 "$HERE/tools/make-services.py" >/dev/null
python3 "$HERE/tools/start-icon.py" >/dev/null
cp -r "$HERE/toolbox" "$OV/Program Files/ExodusOS/Toolbox"
cp "$HERE"/branding/themes/*.theme "$OV/Windows/Resources/Themes/"
cp -r "$HERE/branding/wallpapers" "$OV/Windows/Web/Wallpaper/ExodusOS"
cp "$HERE/branding/lockscreen.jpg" "$OV/Windows/Web/Screen/img100.jpg"
mkdir -p "$OV/Windows/Web/Wallpaper/Windows" "$OV/Windows/Setup/Scripts/windhawk"
cp "$HERE/branding/wallpaper.jpg" "$OV/Windows/Web/Wallpaper/Windows/img0.jpg"
cp "$HERE/branding/wallpaper.jpg" "$OV/Windows/Web/Wallpaper/Windows/img19.jpg"
cp -r "$HERE/payload/windhawk/golden" "$HERE/payload/windhawk/windhawk_setup_offline.exe" \
      "$HERE/payload/windhawk/exodus-windhawk.reg" "$HERE"/payload/windhawk/start*.png "$OV/Windows/Setup/Scripts/windhawk/"
OVERLAY_DIR="$OV" install_exodus_setup "$W" "ExodusOS 11" "${LANG_ID:-en-US}"
rm -rf "$OV"
VOLID=$(echo "$NAME" | sed 's/ExodusOS 11 /EXODUS_/' | tr '[:lower:]' '[:upper:]')
EFI_IMG="efi/microsoft/boot/efisys_noprompt.bin"
[[ -f "$W/$EFI_IMG" ]] || EFI_IMG="efi/microsoft/boot/efisys.bin"
make_iso "$W" "$ISO.new" "${VOLID:-EXODUS}" "$EFI_IMG"
mv -f "$ISO.new" "$ISO"
rm -rf "$W"
echo "Güncellendi: $ISO"
