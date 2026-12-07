#!/usr/bin/env bash
# ExodusOS ISO'sunu QEMU/KVM sanal makinesinde başlatır (UEFI, TPM yok -> bypass'ı da test eder).
# Kullanım: tools/vm-test.sh ExodusOS-11-Lite-v1.0.iso [--fresh]
#   --fresh : sanal diski sıfırdan oluştur (temiz kurulum)
# Kontrol: vm/monitor.sock (QEMU HMP) -> screendump, sendkey
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-}"
[[ -n "$ISO" && -f "$ISO" ]] || { echo "Kullanım: $0 ExodusOS.iso [--fresh]"; exit 1; }
VM="$HERE/vm/${VM_NAME:-exodus}"
mkdir -p "$VM"

CODE=/usr/share/OVMF/OVMF_CODE_4M.fd
VARS_SRC=/usr/share/OVMF/OVMF_VARS_4M.fd
[[ -f $CODE ]] || { echo "OVMF yok: sudo apt install ovmf"; exit 1; }
[[ -w /dev/kvm ]] || { echo "/dev/kvm erişimi yok"; exit 1; }

if [[ "${2:-}" == "--fresh" || ! -f "$VM/disk.qcow2" ]]; then
  rm -f "$VM/disk.qcow2" "$VM/OVMF_VARS.fd"
  qemu-img create -q -f qcow2 "$VM/disk.qcow2" 64G
  cp "$VARS_SRC" "$VM/OVMF_VARS.fd"
fi

RAM_MB=${RAM_MB:-6144}
CPUS=${CPUS:-4}

exec qemu-system-x86_64 \
  -name "${VM_NAME:-exodus}" \
  -enable-kvm -machine q35 -cpu host -smp "$CPUS" -m "$RAM_MB" \
  -drive if=pflash,format=raw,readonly=on,file="$CODE" \
  -drive if=pflash,format=raw,file="$VM/OVMF_VARS.fd" \
  -drive file="$VM/disk.qcow2",if=none,id=disk0,format=qcow2,discard=unmap \
  -device nvme,drive=disk0,serial=EXODUS0,bootindex=0 \
  -drive file="$ISO",media=cdrom,if=none,id=cd0,readonly=on \
  -device ide-cd,drive=cd0,bootindex=1 \
  ${EXTRA_CD:+-drive file="$EXTRA_CD",media=cdrom,if=none,id=cd1,readonly=on -device ide-cd,drive=cd1,bus=ide.1} \
  -netdev user,id=n0 -device e1000e,netdev=n0 \
  -device qemu-xhci -device usb-tablet -device usb-kbd \
  -vga none -device VGA,xres=${XRES:-1920},yres=${YRES:-1080},edid=on \
  -display "${DISPLAY_MODE:-gtk}",zoom-to-fit=on \
  -monitor unix:"$VM/monitor.sock",server,nowait \
  -qmp unix:"$VM/qmp.sock",server,nowait \
  -rtc base=localtime
