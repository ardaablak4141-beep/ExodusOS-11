#!/usr/bin/env bash
# Kullanım: VM_NAME=fresh tools/vm-run.sh betik.ps1 sonuc-oneki
# vm/share/<betik> dosyasını sanal makinede çalıştırır, test onayını verir, vm/inbox/<önek>-*.txt gelince yazdırır.
cd "$(dirname "$0")/.."
export VM_NAME=${VM_NAME:-fresh}
S=$1; P=$2; mkdir -p vm/inbox/old; mv vm/inbox/$P-*.txt vm/inbox/old/ 2>/dev/null
python3 tools/vmctl.py key esc; sleep 1
python3 tools/vmctl.py key meta_l-r; sleep 2
python3 tools/vmctl.py ${TYPECMD:-type} "powershell -ep bypass -c \"iwr http://10.0.2.2:8765/$S -o \$env:TEMP\\$S -useb; & \$env:TEMP\\$S\""
sleep 0.5; python3 tools/vmctl.py key ret
python3 tools/uac-yes.py 90 >/dev/null
for i in $(seq ${WAIT:-150}); do ls vm/inbox/$P-*.txt >/dev/null 2>&1 && break; sleep 4; done
ls -t vm/inbox/$P-*.txt 2>/dev/null | head -1
