#!/usr/bin/env bash
# Windhawk 1.7.3 çevrimdışı kurulumunu resmi GitHub sürümünden indirir ve doğrular (depoda yok: 149 MB).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
F="$HERE/payload/windhawk/windhawk_setup_offline.exe"
SHA=4d93016570f982326eebdfc9068e924ff21f6448534ea32672bb4c1d52a8193b
URL=https://github.com/ramensoftware/windhawk/releases/download/v1.7.3/windhawk_setup_offline.exe
if [[ -f $F ]] && echo "$SHA  $F" | sha256sum -c --quiet 2>/dev/null; then echo "Windhawk zaten var."; exit 0; fi
curl -fL -o "$F.part" "$URL"
echo "$SHA  $F.part" | sha256sum -c --quiet || { rm -f "$F.part"; echo "HATA: sağlama toplamı tutmadı"; exit 1; }
mv "$F.part" "$F"; echo "Windhawk indirildi ve doğrulandı."
