#!/usr/bin/env bash
# Ventoy USB'sindeki ExodusOS ISO'sunu yenisiyle değiştirir ve doğrular (parola gerekmez: USB kullanıcı olarak bağlı).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-$HERE/ExodusOS-11-v1.0.iso}"; MNT="${MNT:-/media/$USER/Ventoy}"
[[ -d $MNT ]] || { echo "Ventoy USB bağlı değil ($MNT)"; exit 1; }
echo "Asıl ISO'nun özeti hesaplanıyor..."; A=$(sha256sum "$ISO" | cut -d' ' -f1)
rm -f "$MNT/$(basename "$ISO")"; sync
echo "Kopyalanıyor (USB ~4 MB/sn, yaklaşık 25-30 dk):"
rsync --info=progress2 --no-perms --no-owner --no-group "$ISO" "$MNT/"
echo "Diske yazılması bekleniyor (sync)..."; sync
echo "Doğrulanıyor (USB'den doğrudan okuma)..."
B=$(dd if="$MNT/$(basename "$ISO")" iflag=direct bs=4M status=none | sha256sum | cut -d' ' -f1)
if [[ $A == "$B" ]]; then echo "TAMAM: USB hazır, ISO doğrulandı ($A)"; else echo "HATA: kopya bozuk! ($A != $B)"; exit 1; fi
