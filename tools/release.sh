#!/usr/bin/env bash
# ExodusOS katman güncellemesi yayınlar (Toolbox klasörü + isteğe bağlı geçiş betiği). Windows dosyası içermez.
# Kullanım: tools/release.sh 1.1            (updates/1.1/notes.md gerekli; updates/1.1/migrate.ps1 isteğe bağlı)
#           DRY=1 tools/release.sh 1.1      (yalnızca paketi üretir: work/release/, yüklemez)
# Paket gizli anahtarla imzalanır (tools/make-signing-key.sh); kurulu sistemler imzasız ya da bozuk paketi reddeder.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; cd "$HERE"
VER="${1:-}"; [[ $VER =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || { echo "Kullanım: $0 <sürüm, örn. 1.1>"; exit 1; }
KEY="${EXODUS_KEY:-${EXODUS_KEYDIR:-$HOME/.config/exodusos/signing}/update-key.pem}"   # yedekle imzalamak: EXODUS_KEY=.../update-key-backup.pem
NOTES="updates/$VER/notes.md"; MIG="updates/$VER/migrate.ps1"
[[ -f $KEY ]] || { echo "İmza anahtarı yok: $KEY (tools/make-signing-key.sh)"; exit 1; }
[[ -f $NOTES ]] || { echo "Sürüm notları yok: $NOTES"; exit 1; }
OUT="$HERE/work/release/$VER"; rm -rf "$OUT"; mkdir -p "$OUT"

# açık anahtar gizli anahtarla eşleşmeli (yanlış anahtarla imzalanan paketi hiçbir sistem kabul etmez)
python3 - "$KEY" toolbox/update-key.xml <<'P'
import sys, subprocess, base64, re
txt = subprocess.run(['openssl','rsa','-in',sys.argv[1],'-noout','-modulus'],capture_output=True,text=True,check=True).stdout
mod = bytes.fromhex(txt.strip().split('=')[1]).lstrip(b'\x00')
xml = open(sys.argv[2]).read()
if base64.b64encode(mod).decode() not in xml: sys.exit('HATA: toolbox/update-key.xml bu gizli anahtarın açık anahtarı değil')
P

if [[ -z ${DRY:-} ]]; then
  [[ -z $(git status --porcelain) ]] || { echo "Önce değişiklikleri işleyin (git status temiz olmalı)."; exit 1; }
  git rev-parse -q --verify "refs/tags/v$VER" >/dev/null && { echo "v$VER zaten yayınlanmış."; exit 1; }
fi
OLDVER=$(cat toolbox/version.txt 2>/dev/null || echo 1.0)
echo "$VER" > toolbox/version.txt

# paket: yalnızca depodaki (git'in izlediği) Toolbox dosyaları -> Windows logolu görseller asla girmez
PKG="exodus-update-$VER.zip"
BASE="${BASE:-base}"   # ISO'nun derlendiği commit (git tag base); sistem dosyalarından yalnızca bundan sonra değişenler girer
git rev-parse -q --verify "refs/tags/$BASE" >/dev/null || { echo "Temel etiket yok: git tag $BASE <ISO commit'i>"; exit 1; }
python3 - "$OUT/$PKG" "$MIG" "$BASE" <<'P'
import sys, subprocess, zipfile, os
def git(*a): return subprocess.run(['git',*a],capture_output=True,text=True,check=True).stdout.split('\n')
files = [f for f in git('ls-files','toolbox') if f and f != 'toolbox/version.txt' and os.path.isfile(f)]
# sistem dosyaları: eşleme updates/system-files.txt, yalnızca temel sürümden bu yana değişenler (+ henüz işlenmemiş değişiklikler)
changed = set(git('diff','--name-only',sys.argv[3])) | set(git('diff','--name-only','--cached',sys.argv[3]))
sysmap = []
for line in open('updates/system-files.txt',encoding='utf-8'):
    line = line.split('#')[0].strip() if not line.lstrip().startswith('#') else ''
    if '->' in line: src, dst = [x.strip() for x in line.split('->')]; sysmap.append((src, dst))
sysfiles = []
for src, dst in sysmap:
    for f in git('ls-files', src):
        if not f or f not in changed or not os.path.isfile(f): continue
        rel = dst if f == src else dst + '/' + f[len(src):].lstrip('/')
        sysfiles.append((f, 'System/' + rel))
with zipfile.ZipFile(sys.argv[1],'w',zipfile.ZIP_DEFLATED) as z:
    for f in files: z.write(f, 'Toolbox/' + f[len('toolbox/'):])
    z.write('toolbox/version.txt', 'Toolbox/version.txt')
    for f, a in sysfiles: z.write(f, a); print('  sistem:', a)
    # geçiş betikleri birikimli: bu sürüme kadarki hepsi girer; sistem kurulu sürümünden yenilerini sırayla çalıştırır
    import glob, re
    vk = lambda v: tuple(int(x) for x in v.split('.'))
    cur = vk(open('toolbox/version.txt').read().strip())
    for mp in sorted(glob.glob('updates/*/migrate.ps1'), key=lambda x: vk(x.split('/')[1])):
        v = mp.split('/')[1]
        if re.fullmatch(r'[0-9]+(\.[0-9]+)+', v) and vk(v) <= cur: z.write(mp, f'migrate/{v}.ps1'); print('  geçiş:', v)
print(len(files) + 1, 'Toolbox dosyası,', len(sysfiles), 'sistem dosyası paketlendi')
P

python3 - "$OUT" "$PKG" "$VER" "$NOTES" <<'P'
import sys, json, hashlib, os, datetime
out, pkg, ver, notes = sys.argv[1:]
data = open(os.path.join(out, pkg),'rb').read()
m = {'version': ver, 'date': datetime.date.today().isoformat(), 'package': pkg,
     'sha256': hashlib.sha256(data).hexdigest(), 'size': len(data),
     'notes': open(notes, encoding='utf-8').read().strip()}
open(os.path.join(out,'manifest.json'),'w',encoding='utf-8').write(json.dumps(m, ensure_ascii=False, indent=1))
P
openssl dgst -sha256 -sign "$KEY" -out "$OUT/manifest.sig" "$OUT/manifest.json"
openssl dgst -sha256 -verify <(openssl rsa -in "$KEY" -pubout 2>/dev/null) -signature "$OUT/manifest.sig" "$OUT/manifest.json" >/dev/null
echo "İmzalandı: $OUT"; ls -la "$OUT"

if [[ -n ${DRY:-} ]]; then echo "$OLDVER" > toolbox/version.txt; echo "DRY: yüklenmedi."; exit 0; fi
git add toolbox/version.txt && git commit -q -m "ExodusOS $VER" && git push -q
gh release create "v$VER" --title "ExodusOS $VER" --notes-file "$NOTES" --target "$(git rev-parse HEAD)" \
  "$OUT/$PKG" "$OUT/manifest.json" "$OUT/manifest.sig"
echo "Yayınlandı: ExodusOS $VER. Kurulu sistemler bir gün içinde (ya da Toolbox > Güncelleme > Şimdi denetle ile hemen) alır."
