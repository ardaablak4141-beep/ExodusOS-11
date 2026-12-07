#!/usr/bin/env bash
# N saniye bekleyip ekran görüntüsü alır (arka planda çalıştırılır). Kullanım: tools/vmwait.sh <saniye> <ad>
sleep "$1"; exec "$(dirname "$0")/vmsnap.sh" "$2"
