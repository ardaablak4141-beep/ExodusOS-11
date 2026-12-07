#!/usr/bin/env bash
# Uzun işlerde sıcaklık koruması: işlemci HOT°C'yi geçerse wimlib duraklatılır, COOL°C'ye inince sürer.
# VMNAME verilirse sanal makine QEMU'nun kendi stop/cont komutuyla duraklatılır (SIGSTOP/SIGCONT QEMU'yu çökertebiliyor).
HOT=${HOT:-88}; COOL=${COOL:-75}; paused=0
temp() { sensors | awk '/Package id 0/{gsub(/[+°C]/,"",$4); print int($4)}'; }
while P=$(pgrep -x "${PROC:-wimlib-imagex}" | tr "\n" " "); [[ -n "$P" ]]; do
  t=$(temp)
  if (( t >= HOT && paused == 0 )); then
    if [[ -n "${VMNAME:-}" ]]; then VM_NAME=$VMNAME python3 "$(dirname "$0")/vmctl.py" cmd stop >/dev/null; else kill -s STOP $P; fi
    paused=1; echo "$(date +%T) duraklatıldı ${t}°C"; fi
  if (( t <= COOL && paused == 1 )); then
    if [[ -n "${VMNAME:-}" ]]; then VM_NAME=$VMNAME python3 "$(dirname "$0")/vmctl.py" cmd cont >/dev/null; else kill -s CONT $P; fi
    paused=0; echo "$(date +%T) sürüyor ${t}°C"; fi
  sleep 2
done
echo "$(date +%T) koruma bitti"
