#!/usr/bin/env bash
# Sanal makine ekran görüntüsü + küçük kopya. Kullanım: tools/vmsnap.sh <ad> [genişlik]
cd "$(dirname "$0")/.."
S=/tmp/claude-1000/s/396140037209/scratchpad
python3 tools/vmctl.py shot "$S/$1.png" >/dev/null || exit 1
python3 -I -c "
from PIL import Image; im=Image.open('$S/$1.png'); print('boyut', im.size)
w=${2:-960}; im.convert('RGB').resize((w,int(w*im.size[1]/im.size[0]))).save('$S/$1s.png')"
