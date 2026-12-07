#!/usr/bin/env bash
# Sesli + masaüstü bildirimi. Kullanım: tools/notify.sh "Mesaj"
MSG="${1:-ExodusOS bildirimi}"
SND=/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga
command -v notify-send >/dev/null && notify-send -u critical -a ExodusOS "ExodusOS" "$MSG" 2>/dev/null
for _ in 1 2; do
  { paplay "$SND" || pw-play "$SND"; } 2>/dev/null
done
command -v spd-say >/dev/null && spd-say -l tr -w "$MSG" 2>/dev/null
exit 0
