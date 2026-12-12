#!/usr/bin/env bash
# KWin rule: open the od-receiver window (app id app.opendisplay.Receiver) with a client area of exactly the
# stream's size in physical pixels, so the Mac's picture is shown 1:1. Applied only when the window opens.
# Defaults: a 2880x1864 Mac panel (MacBook Air 15", display at Default), monitor scale 1.5, on a 2560x1440-point
# output whose top-left is at x=2560. Title bar 28 px + borders 5 px (Breeze) are added to the frame.
# Re-running replaces the rule (matched by its description).
set -euo pipefail
W=${W:-2880} H=${H:-1864} SCALE=${SCALE:-1.5} OUT_X=${OUT_X:-2560} OUT_W=${OUT_W:-2560} OUT_H=${OUT_H:-1440}
TITLE=${TITLE:-28} BORDER=${BORDER:-5}
desc="OpenDisplay receiver: 1:1 for a ${W}x${H} Mac at ${SCALE}x"
read -r cw ch < <(awk -v w="$W" -v h="$H" -v s="$SCALE" 'BEGIN{printf "%d %d\n", (w/s)+0.999, (h/s)+0.999}')
fw=$((cw + 2 * BORDER)); fh=$((ch + TITLE + BORDER))
x=$((OUT_X + (OUT_W - fw) / 2)); y=$(((OUT_H - fh) / 2))
rc=kwinrulesrc
order=$(kreadconfig6 --file $rc --group General --key Order)
for g in ${order//,/ }; do
  case "$(kreadconfig6 --file $rc --group "$g" --key Description)" in "OpenDisplay receiver:"*) u=$g ;; esac
done
if [ -z "${u:-}" ]; then
  u=$(cat /proc/sys/kernel/random/uuid)
  kwriteconfig6 --file $rc --group General --key Order "${order:+$order,}$u"
  n=$(kreadconfig6 --file $rc --group General --key count); [ -n "$n" ] && kwriteconfig6 --file $rc --group General --key count $((n + 1))
fi
k() { kwriteconfig6 --file $rc --group "$u" --key "$1" "$2"; }
k Description "$desc"; k wmclass app.opendisplay.Receiver; k wmclassmatch 1; k wmclasscomplete false; k types 1
k size "$fw,$fh"; k sizerule 3; k position "$x,$y"; k positionrule 3
qdbus6 org.kde.KWin /KWin reconfigure
echo "rule $u: frame ${fw}x${fh} at $x,$y (client ${cw}x${ch} = ${W}x${H} physical at ${SCALE}x)"
