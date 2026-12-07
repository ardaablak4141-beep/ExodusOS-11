#!/usr/bin/env bash
# toolbox/ExodusMemory.exe: ExodusOS Memory (penceresiz bellek iyileştirici; zamanlanmış görevler başlatır)
set -e; cd "$(dirname "$0")"
python3 ../tools/memory-icon.py >/dev/null
x86_64-w64-mingw32-windres memory.rc -O coff -o /tmp/exodus-memory.res
x86_64-w64-mingw32-gcc -O2 -Wall -municode -mwindows -static -s -o ../toolbox/ExodusMemory.exe memory.c /tmp/exodus-memory.res -lpsapi -lshell32 -lshlwapi -ladvapi32 -ldwmapi -lgdi32
