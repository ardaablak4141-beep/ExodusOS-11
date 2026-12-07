#!/usr/bin/env bash
# ExodusOS kurulum USB'si: Ventoy kurar, ISO'yu kopyalar, doğrular.
# Kullanım: sudo tools/usb-ventoy.sh [ISO]   (USB takılı olmalı; USB'deki HER ŞEY silinir)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-$HERE/ExodusOS-11-v1.0.iso}"
VDIR="${VDIR:-$(getent passwd "${SUDO_USER:-$USER}" | cut -d: -f6)/ventoy-dl/ventoy-1.1.19}"
[[ $EUID -eq 0 ]] || { echo "sudo ile çalıştırın: sudo $0"; exit 1; }
[[ -f "$ISO" ]] || { echo "ISO yok: $ISO"; exit 1; }

mapfile -t USBS < <(lsblk -dnpo NAME,TRAN | awk '$2=="usb"{print $1}')
[[ ${#USBS[@]} -gt 0 ]] || { echo "USB bellek bulunamadı. Takıp tekrar deneyin."; exit 1; }
if [[ ${#USBS[@]} -gt 1 ]]; then
  echo "Birden çok USB disk var:"; lsblk -dpo NAME,SIZE,MODEL "${USBS[@]}"
  read -rp "Hangisi? (örn. /dev/sdb): " DEV
else DEV=${USBS[0]}; fi
[[ " ${USBS[*]} " == *" $DEV "* ]] || { echo "Geçersiz seçim."; exit 1; }

ISOSZ=$(stat -c %s "$ISO"); DEVSZ=$(blockdev --getsize64 "$DEV")
(( DEVSZ > ISOSZ + 200*1024*1024 )) || { echo "USB çok küçük (en az 8 GB gerekli)."; exit 1; }
echo; lsblk -po NAME,SIZE,MODEL,LABEL,MOUNTPOINTS "$DEV"; echo
echo "DİKKAT: $DEV üzerindeki TÜM veriler silinecek."
read -rp "Devam etmek için evet yazın: " ok; [[ ${ok,,} == evet ]] || { echo "İptal edildi."; exit 1; }

umount "$DEV"?* 2>/dev/null || true
# -s: Güvenli Önyükleme desteği (ilk açılışta bir kez anahtar kaydı istenir)
(cd "$VDIR" && echo -e "y\ny" | ./Ventoy2Disk.sh -I -s "$DEV")
sync; sleep 3; partprobe "$DEV" 2>/dev/null || true; sleep 2

MNT=$(mktemp -d); mount "${DEV}1" "$MNT" 2>/dev/null || mount "${DEV}p1" "$MNT"
echo "ISO kopyalanıyor (6-7 GB, birkaç dakika sürer)..."
cp --no-preserve=all "$ISO" "$MNT/"; sync
echo "Doğrulanıyor..."
A=$(sha256sum "$ISO" | cut -d' ' -f1)
echo 3 > /proc/sys/vm/drop_caches
B=$(sha256sum "$MNT/$(basename "$ISO")" | cut -d' ' -f1)
umount "$MNT"; rmdir "$MNT"
if [[ $A == "$B" ]]; then echo "TAMAM: USB hazır, ISO doğrulandı ($A)."; else echo "HATA: kopya bozuk! ($A != $B)"; exit 1; fi
