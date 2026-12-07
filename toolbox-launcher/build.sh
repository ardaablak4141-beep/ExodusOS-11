#!/usr/bin/env bash
# toolbox/ExodusToolbox.exe: simgeli, yönetici isteyen, konsolsuz Toolbox başlatıcısı
set -e; cd "$(dirname "$0")"
x86_64-w64-mingw32-windres launcher.rc -O coff -o /tmp/exodus-launcher.res
x86_64-w64-mingw32-gcc -O2 -Wall -municode -mwindows -static -s -o ../toolbox/ExodusToolbox.exe launcher.c /tmp/exodus-launcher.res -lshlwapi -lshell32
