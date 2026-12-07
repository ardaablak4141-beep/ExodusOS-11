#!/usr/bin/env bash
# ExodusOS - Windows 11 ISO'sundan kendi hafif ISO'nu üretir.
#   Lite      : bloatware, Edge, OneDrive, Copilot, telemetri yok; Defender + Update var.
#   Superlite : Lite + Defender kapalı, otomatik güncelleme kapalı, WinRE/hazırda bekletme/arama dizini yok.
# Kullanım: ./build.sh Win11.iso [cikti.iso]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$HERE/tools/fetch-windhawk.sh"   # depoda yok (149 MB); yoksa indirir, varsa doğrular
source "$HERE/installer/installer-media.sh"
SRC_ISO="${1:-}"
WORK="${WORK:-$HERE/work}"
VERSION="1.0"

die()  { echo "HATA: $*" >&2; exit 1; }

info() { echo -e "\n==> $*"; }

[[ -n "$SRC_ISO" && -f "$SRC_ISO" ]] || die "Kullanım: $0 Win11.iso [cikti.iso]"

for bin in wimlib-imagex 7z genisoimage x86_64-w64-mingw32-gcc; do
  command -v "$bin" >/dev/null || die "'$bin' yok. Kur: sudo apt install wimtools p7zip-full genisoimage mingw-w64 libwin-hivex-perl"
done
# Toolbox başlatıcısı (simgeli, konsolsuz ExodusToolbox.exe)
"$HERE/toolbox-launcher/build.sh" || die "Toolbox başlatıcısı derlenemedi"
"$HERE/memory-opt/build.sh" || die "Bellek iyileştirici derlenemedi"
python3 "$HERE/tools/make-strings.py" >/dev/null || die "Toolbox çevirileri üretilemedi"
python3 "$HERE/tools/make-services.py" >/dev/null
python3 "$HERE/tools/start-icon.py" >/dev/null
# Windows logolu duvar kâğıtları (Microsoft markası) depoda yok: depodan derlenirse ExodusOS logolu olan kullanılır
for f in wallpaper.jpg lockscreen.jpg wallpapers/exodus.jpg; do
  [[ -f "$HERE/branding/$f" ]] || cp "$HERE/branding/wallpapers/logo.jpg" "$HERE/branding/$f"
done
[[ -f "$HERE/toolbox/assets/thumbs/exodus.jpg" ]] || cp "$HERE/toolbox/assets/thumbs/logo.jpg" "$HERE/toolbox/assets/thumbs/exodus.jpg"
for f in wallpaper.jpg lockscreen.jpg oemlogo.bmp user/user.png wallpapers/exodus.jpg themes/exodus.theme ../toolbox/assets/exodus.ico; do
  [[ -f "$HERE/branding/$f" ]] || die "branding/$f yok. Önce: python3 tools/make-branding.py"
done

free_gb=$(df -BG --output=avail "$HERE" | tail -1 | tr -dc 0-9)
(( free_gb >= 20 )) || die "En az 20 GB boş alan gerekli (şu an ${free_gb} GB)."

# Tek ISO, iki imaj: 1 = ExodusOS 11 Lite (Defender ile), 2 = ExodusOS 11 Superlite.
# Kullanıcı kurulum sihirbazında seçer. Ortak dosyalar bir kez saklanır (ISO pek büyümez).
command -v hivexregedit >/dev/null || die "Superlite imajı için hivexregedit gerekli: sudo apt install libwin-hivex-perl"
OUT_ISO="${2:-$HERE/ExodusOS-11-v${VERSION}.iso}"

# ---------- 1. ISO'yu aç ----------
info "ISO açılıyor -> $WORK/iso"
rm -rf "$WORK"; mkdir -p "$WORK/iso" "$WORK/hives"
7z x -y -bso0 -bsp1 "$SRC_ISO" -o"$WORK/iso"
chmod -R u+w "$WORK/iso"

SRC_WIM="$WORK/iso/sources/install.wim"
[[ -f "$SRC_WIM" ]] || SRC_WIM="$WORK/iso/sources/install.esd"
[[ -f "$SRC_WIM" ]] || die "ISO'da sources/install.wim veya install.esd yok. Bu bir Windows 11 ISO'su mu?"

# ---------- 2. Sürüm seç ----------
info "ISO içindeki sürümler:"
wimlib-imagex info "$SRC_WIM" | awk -F': *' '/^Index/{i=$2} /^Name/{print "  [" i "] " $2}'
default_idx=$(wimlib-imagex info "$SRC_WIM" \
  | awk -F': *' '/^Index/{i=$2} /^Name/ && $2 ~ /^Windows 11 Pro$/{print i; exit}')
default_idx="${default_idx:-1}"
IDX="${EDITION_INDEX:-}"
[[ -z "$IDX" && -t 0 ]] && read -rp "Hangi sürüm? [${default_idx}]: " IDX
IDX="${IDX:-$default_idx}"
[[ "$IDX" =~ ^[0-9]+$ ]] || die "Geçersiz numara."

# ---------- 4. Tek sürümü dışa aktar ----------
info "Sürüm $IDX ayrı bir imaja aktarılıyor"
WIM="$WORK/install.wim"
wimlib-imagex export "$SRC_WIM" "$IDX" "$WIM" \
  "ExodusOS 11 Lite" "ExodusOS 11 Lite v${VERSION}" --compress=LZX --threads=${THREADS:-6}
wimlib-imagex info "$WIM" 1 \
  --image-property "DISPLAYNAME=ExodusOS 11 Lite" \
  --image-property "DISPLAYDESCRIPTION=ExodusOS 11 Lite v${VERSION}"
rm -f "$WORK/iso/sources/install.wim" "$WORK/iso/sources/install.esd"

# ---------- 5. Superlite: çevrimdışı kayıt düzenleme ----------
info "Superlite için SYSTEM kayıt dosyası hazırlanıyor (Defender, WaaSMedic, arama dizini kapalı)"
wimlib-imagex extract "$WIM" 1 /Windows/System32/config/SYSTEM \
  --dest-dir="$WORK/hives" --no-acls --no-attributes
chmod u+w "$WORK/hives/SYSTEM"
hivexregedit --merge --prefix 'HKEY_LOCAL_MACHINE\SYSTEM' \
  "$WORK/hives/SYSTEM" "$HERE/payload/superlite.reg"

# ---------- 6. İmajı düzenle ----------
info "İmaj düzenleniyor (Edge/OneDrive siliniyor, marka ve scriptler ekleniyor)"
echo "lite" > "$WORK/mode.txt"
B="$HERE/branding"
{
  cat <<EOF
delete --force --recursive "/Program Files (x86)/Microsoft/Edge"
delete --force --recursive "/Program Files (x86)/Microsoft/EdgeCore"
delete --force --recursive "/Program Files (x86)/Microsoft/EdgeUpdate"
delete --force "/Windows/System32/OneDriveSetup.exe"
delete --force "/Windows/SysWOW64/OneDriveSetup.exe"
add "$HERE/payload/lite.ps1" "/Windows/Setup/Scripts/lite.ps1"
add "$HERE/toolbox" "/Program Files/ExodusOS/Toolbox"
add "$HERE/payload/windhawk/windhawk_setup_offline.exe" "/Windows/Setup/Scripts/windhawk/windhawk_setup_offline.exe"
add "$HERE/payload/windhawk/golden" "/Windows/Setup/Scripts/windhawk/golden"
add "$HERE/payload/windhawk/exodus-windhawk.reg" "/Windows/Setup/Scripts/windhawk/exodus-windhawk.reg"
add "$HERE/payload/windhawk/start.png" "/Windows/Setup/Scripts/windhawk/start.png"
add "$HERE/payload/windhawk/start@2x.png" "/Windows/Setup/Scripts/windhawk/start@2x.png"
add "$WORK/mode.txt" "/Windows/Setup/Scripts/mode.txt"
add "$B/oemlogo.bmp"    "/Windows/Web/ExodusOS/oemlogo.bmp"
add "$B/wallpapers"     "/Windows/Web/Wallpaper/ExodusOS"
add "$B/wallpaper.jpg"  "/Windows/Web/Wallpaper/Windows/img0.jpg"
add "$B/wallpaper.jpg"  "/Windows/Web/Wallpaper/Windows/img19.jpg"
add "$B/lockscreen.jpg"             "/Windows/Web/Screen/img100.jpg"
add "$B/wallpapers/gezegen.jpg"     "/Windows/Web/Screen/img101.jpg"
add "$B/wallpapers/dalga.jpg"       "/Windows/Web/Screen/img102.jpg"
add "$B/wallpapers/neon-sehir.jpg"  "/Windows/Web/Screen/img103.jpg"
add "$B/wallpapers/galaksi.jpg"     "/Windows/Web/Screen/img104.jpg"
add "$B/wallpapers/gol.jpg"         "/Windows/Web/Screen/img105.jpg"
delete --force --recursive "/Windows/Web/4K"
EOF
  for t in "$B"/themes/*.theme; do
    echo "add \"$t\" \"/Windows/Resources/Themes/$(basename "$t")\""
  done
  for f in user.png user.bmp user-192.png user-48.png user-40.png user-32.png; do
    echo "add \"$B/user/$f\" \"/ProgramData/Microsoft/User Account Pictures/$f\""
  done
} > "$WORK/update.txt"
wimlib-imagex update "$WIM" 1 < "$WORK/update.txt"

# ---------- 6b. Superlite imajı (imaj 2) ----------
info "Superlite imajı oluşturuluyor"
wimlib-imagex export "$WIM" 1 "$WIM" "ExodusOS 11 Superlite" "ExodusOS 11 Superlite v${VERSION}"
wimlib-imagex info "$WIM" 2 \
  --image-property "DISPLAYNAME=ExodusOS 11 Superlite" \
  --image-property "DISPLAYDESCRIPTION=ExodusOS 11 Superlite v${VERSION}"
echo "superlite" > "$WORK/mode-super.txt"
printf '%s\n' \
  "add \"$WORK/mode-super.txt\" \"/Windows/Setup/Scripts/mode.txt\"" \
  "add \"$WORK/hives/SYSTEM\" \"/Windows/System32/config/SYSTEM\"" \
  "delete --force \"/Windows/System32/config/SYSTEM.LOG1\"" \
  "delete --force \"/Windows/System32/config/SYSTEM.LOG2\"" \
  "delete --force \"/Windows/System32/Recovery/Winre.wim\"" \
  "delete --force \"/Windows/System32/Recovery/winre.wim\"" > "$WORK/update-super.txt"
wimlib-imagex update "$WIM" 2 < "$WORK/update-super.txt"

# ---------- 7. Maksimum sıkıştırma (ESD) ----------
info "LZMS solid sıkıştırma ile install.esd oluşturuluyor (10-20 dk sürebilir)"
wimlib-imagex export "$WIM" all "$WORK/iso/sources/install.esd" --solid --threads=${THREADS:-6}
rm -f "$WIM"

# ---------- 8. boot.wim küçült (sadece Kurulum imajı) ----------
info "boot.wim küçültülüyor"
wimlib-imagex export "$WORK/iso/sources/boot.wim" 2 "$WORK/boot.wim" --boot
mv -f "$WORK/boot.wim" "$WORK/iso/sources/boot.wim"

# ---------- 9. ExodusOS Kurulum sihirbazı ----------
# Windows Kurulumu yerine ExodusOS'un kendi sihirbazı açılır (hesap, disk, kurulum).
info "ExodusOS Kurulum sihirbazı ekleniyor"
LANG_ID=$(wimlib-imagex info "$WORK/iso/sources/install.esd" 1 | awk -F': *' '/^Languages/{print $2; exit}' | awk '{print $1}')
install_exodus_setup "$WORK/iso" "ExodusOS 11" "${LANG_ID:-en-US}"

# ---------- 10. ISO oluştur (BIOS + UEFI) ----------
info "ISO oluşturuluyor -> $OUT_ISO"
EFI_IMG="efi/microsoft/boot/efisys_noprompt.bin"
[[ -f "$WORK/iso/$EFI_IMG" ]] || EFI_IMG="efi/microsoft/boot/efisys.bin"
VOLID="EXODUSOS_11"
rm -f "$OUT_ISO"
make_iso "$WORK/iso" "$OUT_ISO" "$VOLID" "$EFI_IMG"

rm -rf "$WORK"
info "Bitti: $OUT_ISO ($(du -h "$OUT_ISO" | cut -f1))"
echo "USB'ye yazmak için Ventoy kullanabilir ya da önce sanal makinede deneyebilirsin."
