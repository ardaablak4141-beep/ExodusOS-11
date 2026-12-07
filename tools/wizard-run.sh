#!/usr/bin/env bash
# Sanal makinede ExodusOS sihirbazını varsayılanlarla geçer. Kullanım: VM_NAME=fresh tools/wizard-run.sh [lite|superlite]
cd "$(dirname "$0")/.."; E=${1:-lite}; V="python3 tools/vmctl.py"
$V click 1193 731; sleep 3                       # Dil -> İleri
$V click 1193 731; sleep 3                       # Karşılama -> Kurulumu başlat
[[ $E == superlite ]] && { $V click 1131 562; sleep 1; }
$V click 1193 731; sleep 3                       # Sürüm -> İleri
$V click 786 483; sleep 0.5; $V type exodus; sleep 0.5
$V click 1193 731; sleep 3                       # Hesap -> İleri
$V click 637 676; sleep 0.5; $V click 1193 731   # Disk onayı -> Kur
