#!/usr/bin/env bash
# Sanal makinede ölçüm betiğini çalıştırır, test onay penceresini onaylar, sonucu vm/results'a alır.
cd "$(dirname "$0")/.."
export VM_NAME=${VM_NAME:-fresh}
python3 tools/vmctl.py key esc; sleep 1
python3 tools/vmctl.py key meta_l-r; sleep 2
python3 tools/vmctl.py ${TYPECMD:-type} 'powershell -noexit -ep bypass -c "iwr http://10.0.2.2:8765/measure.ps1 -o $env:TEMP\m.ps1 -useb; & $env:TEMP\m.ps1"'
sleep 0.5; python3 tools/vmctl.py key ret
python3 tools/uac-yes.py 90
for i in $(seq 60); do ls vm/inbox/measure-*.txt >/dev/null 2>&1 && break; sleep 4; done
mkdir -p vm/results; mv vm/inbox/measure-*.txt vm/results/ 2>/dev/null; ls -t vm/results | head -1
