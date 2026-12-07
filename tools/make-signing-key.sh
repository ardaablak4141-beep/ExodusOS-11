#!/usr/bin/env bash
# Güncelleme imza anahtarı üretir (BİR KEZ). Kullanım: tools/make-signing-key.sh [ad]   (ad: update-key | update-key-backup)
# Gizli anahtar yalnızca bu bilgisayarda kalır (şifresiz hâli depoya ASLA girmez); açık anahtarı keys/<ad>.pub.pem olarak
# depoya girer. toolbox/update-key.xml, keys/ altındaki TÜM açık anahtarlardan üretilir: sistemler bunlardan herhangi
# biriyle imzalanmış paketi kabul eder (ana anahtar kaybolursa yedekle yayınlamaya devam edilir).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="${1:-update-key}"; KEYDIR="${EXODUS_KEYDIR:-$HOME/.config/exodusos/signing}"; KEY="$KEYDIR/$NAME.pem"
mkdir -p "$HERE/keys" "$KEYDIR"; chmod 700 "$KEYDIR"
if [[ -f $KEY ]]; then echo "Anahtar zaten var: $KEY"
elif [[ -f $HERE/keys/$NAME.pub.pem ]]; then echo "Açık anahtar var, gizlisi bu bilgisayarda yok (şifreli yedekten açılabilir): $NAME"
else (umask 077; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$KEY" 2>/dev/null); echo "Gizli anahtar üretildi: $KEY"; fi
[[ -f $KEY ]] && openssl pkey -in "$KEY" -pubout -out "$HERE/keys/$NAME.pub.pem"
python3 - "$HERE/keys" "$HERE/toolbox/update-key.xml" <<'P'
import sys, subprocess, base64, re, glob
parts = []
for f in sorted(glob.glob(sys.argv[1] + '/*.pub.pem')):
    txt = subprocess.run(['openssl','pkey','-pubin','-in',f,'-noout','-text'],capture_output=True,text=True,check=True).stdout
    m = re.search(r'Modulus:\s*\n((?:\s+[0-9a-f:]+\n)+)', txt).group(1)
    mod = bytes.fromhex(re.sub(r'[\s:]','',m)).lstrip(b'\x00')
    e = int(re.search(r'Exponent: (\d+)', txt).group(1)); exp = e.to_bytes((e.bit_length()+7)//8,'big')
    parts.append('<RSAKeyValue><Modulus>%s</Modulus><Exponent>%s</Exponent></RSAKeyValue>' % (base64.b64encode(mod).decode(), base64.b64encode(exp).decode()))
open(sys.argv[2],'w').write('<Keys>\n' + '\n'.join(parts) + '\n</Keys>\n')
print(len(parts), 'açık anahtar ->', sys.argv[2])
P
