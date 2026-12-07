#!/usr/bin/env bash
# Güncelleme imza anahtarını BİR KEZ üretir. Gizli anahtar yalnızca bu bilgisayarda kalır (depoya ASLA girmez);
# açık anahtar toolbox/update-key.xml olarak her ExodusOS kurulumuna gider ve imzasız paketleri reddettirir.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEYDIR="${EXODUS_KEYDIR:-$HOME/.config/exodusos/signing}"
KEY="$KEYDIR/update-key.pem"
if [[ -f $KEY ]]; then echo "Anahtar zaten var: $KEY (yenisini üretmek eski kurulumların güncelleme almasını keser)"; else
  mkdir -p "$KEYDIR"; chmod 700 "$KEYDIR"
  (umask 077; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$KEY")
  echo "Gizli anahtar üretildi: $KEY  -> YEDEKLEYİN (kaybolursa kurulu sistemlere güncelleme gönderilemez)"
fi
# açık anahtar: .NET RSAKeyValue biçimi (Windows tarafı RSACng ile doğrular)
python3 - "$KEY" "$HERE/toolbox/update-key.xml" <<'P'
import sys, subprocess, base64, re
txt = subprocess.run(['openssl','rsa','-in',sys.argv[1],'-noout','-text'],capture_output=True,text=True,check=True).stdout
m = re.search(r'modulus:\s*\n((?:\s+[0-9a-f:]+\n)+)', txt).group(1)
mod = bytes.fromhex(re.sub(r'[\s:]','',m)).lstrip(b'\x00')
e = int(re.search(r'publicExponent: (\d+)', txt).group(1)); exp = e.to_bytes((e.bit_length()+7)//8,'big')
open(sys.argv[2],'w').write('<RSAKeyValue><Modulus>%s</Modulus><Exponent>%s</Exponent></RSAKeyValue>\n' %
    (base64.b64encode(mod).decode(), base64.b64encode(exp).decode()))
print('Açık anahtar:', sys.argv[2])
P
