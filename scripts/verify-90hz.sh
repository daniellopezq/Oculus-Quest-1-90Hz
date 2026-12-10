#!/usr/bin/env bash
# verify-90hz.sh - read-only 90 Hz / accountless state check for a Quest 1.
#
# Nothing is written to the headset. Safe to run at any time.
#
#   ./verify-90hz.sh                 # use "adb" from PATH
#   ANDROID_SERIAL=192.168.1.50:5555 ./verify-90hz.sh
#   ADB=/path/to/adb ./verify-90hz.sh
#
# Requires: adb, and root on the device for the panel-clock checks (Magisk su).

set -uo pipefail

ADB="${ADB:-adb}"
OK=0
BAD=0
SKIP=0

if [ -n "${ANDROID_SERIAL:-}" ]; then
  adb_() { "$ADB" -s "$ANDROID_SERIAL" "$@"; }
else
  adb_() { "$ADB" "$@"; }
fi

# sh <cmd>            -> run as the shell user
sh_()  { adb_ shell "$1" 2>/dev/null | tr -d '\r'; }
# su_ <cmd>           -> run as root (falls through silently if su is absent)
su_()  { adb_ shell "su -c '$1'" 2>/dev/null | tr -d '\r'; }

ok()   { OK=$((OK+1));   printf '  [ OK ] %s\n' "$1"; }
bad()  { BAD=$((BAD+1)); printf '  [FAIL] %s\n' "$1"; }
skip() { SKIP=$((SKIP+1)); printf '  [ -- ] %s\n' "$1"; }
note() { printf '         %s\n' "$1"; }

section() { printf '\n== %s\n' "$1"; }

printf 'Quest 1 90 Hz verification\n'
printf 'adb: %s\n' "$ADB"

# --------------------------------------------------------------------------
section "0. device"
STATE=$(adb_ get-state 2>/dev/null | tr -d '\r')
if [ "$STATE" = "device" ]; then
  ok "adb state: device"
else
  bad "adb state: ${STATE:-<none>} - connect the headset (adb connect <ip>:5555)"
  printf '\nCannot continue without a device.\n'
  exit 1
fi

BUILD=$(sh_ 'getprop ro.build.version.incremental')
if [ "$BUILD" = "49845030443200410" ]; then
  ok "firmware: $BUILD (v50, final)"
else
  bad "firmware: ${BUILD:-<empty>} - these patches target 49845030443200410"
fi

SLOT=$(sh_ 'getprop ro.boot.slot_suffix')
LOCKED=$(sh_ 'getprop ro.boot.flash.locked')
VBS=$(sh_ 'getprop ro.boot.verifiedbootstate')
ok "slot: ${SLOT:-?}"
if [ "$LOCKED" = "0" ] || [ "$VBS" = "orange" ]; then
  ok "bootloader: unlocked (flash.locked=${LOCKED:-?}, verifiedbootstate=${VBS:-?})"
else
  bad "bootloader: still locked? (flash.locked=${LOCKED:-?}, verifiedbootstate=${VBS:-?})"
fi

# --------------------------------------------------------------------------
section "1. refresh-rate property"
RATE=$(sh_ 'getprop debug.oculus.refreshRate')
if [ "$RATE" = "90" ]; then
  ok "debug.oculus.refreshRate = 90"
elif [ -z "$RATE" ]; then
  bad "debug.oculus.refreshRate unset - 90 Hz not applied (or stock slot)"
else
  bad "debug.oculus.refreshRate = $RATE"
fi

# --------------------------------------------------------------------------
section "2. display modes"
MODES=$(sh_ 'dumpsys display | grep -oE "fps=[0-9.]+" | sort -u' | tr '\n' ' ')
MODES=$(printf '%s' "$MODES" | sed 's/ $//')
if printf '%s' "$MODES" | grep -q 'fps=90' && ! printf '%s' "$MODES" | grep -q 'fps=72'; then
  ok "single 90 Hz mode: $MODES"
elif printf '%s' "$MODES" | grep -q 'fps=90'; then
  bad "90 present but 72 still listed: $MODES"
else
  bad "no 90 Hz mode: ${MODES:-<none>}"
fi

# --------------------------------------------------------------------------
section "3. panel clock vs composer (needs root)"
PCLK=$(su_ 'cat /sys/kernel/debug/clk/pclk0_clk_src/rate')
BITCLK=$(sh_ 'cat /sys/class/graphics/fb0/dynamic_bitclk')

if [ -z "$PCLK" ]; then
  skip "panel pclk unreadable - is Magisk su granted? (Magisk > Superuser > Shell > Grant)"
elif [ -z "$BITCLK" ]; then
  skip "dynamic_bitclk unreadable"
else
  WANT=$((BITCLK / 6))
  DIFF=$((WANT - PCLK)); [ "$DIFF" -lt 0 ] && DIFF=$((-DIFF))
  TOL=$((WANT / 100))
  note "pclk0_clk_src   $PCLK Hz"
  note "dynamic_bitclk  $BITCLK Hz  /6 = $WANT"
  if [ "$DIFF" -le "$TOL" ]; then
    ok "panel clock matches composer (delta ${DIFF} Hz)"
  else
    bad "panel clock mismatch, delta ${DIFF} Hz - sleep/wake once, then recheck"
  fi
fi

# --------------------------------------------------------------------------
section "4. module log"
LOG=$(su_ 'tail -5 /data/adb/q1_90hz.log')
if [ -z "$LOG" ]; then
  skip "no /data/adb/q1_90hz.log - vd90hz module not installed"
else
  printf '%s\n' "$LOG" | sed 's/^/         /'
  if printf '%s' "$LOG" | grep -q 'panel clock resynced for 90'; then
    ok "log reports: panel clock resynced for 90"
  elif printf '%s' "$LOG" | grep -q 'already correct'; then
    ok "log reports: panel clock already correct"
  else
    bad "log has no successful resync line"
  fi
fi

# --------------------------------------------------------------------------
section "5. frames (last 60 logcat samples)"
FPS=$(sh_ 'logcat -d | grep -oE "FPS=[0-9]+/[0-9]+" | tail -60 | sort | uniq -c | sort -rn')
if [ -z "$FPS" ]; then
  skip "no FPS samples - start a VR app (Steam Link) for a minute first"
else
  printf '%s\n' "$FPS" | sed 's/^/         /'
  if printf '%s' "$FPS" | grep -qE 'FPS=90/90'; then
    ok "presenting at 90/90"
  else
    bad "no 90/90 samples"
  fi
fi

STALE=$(sh_ 'logcat -d | grep "VrApi" | grep "FPS=" | tail -5 | grep -oE "Stale=[0-9]+" | tr "\n" " "')
if [ -n "$STALE" ]; then
  note "recent $STALE  (0 across samples = real unique frames)"
fi

# --------------------------------------------------------------------------
section "6. system sanity"
ENFORCE=$(sh_ 'cat /sys/fs/selinux/enforce')
if [ "$ENFORCE" = "1" ]; then ok "SELinux enforcing"; else bad "SELinux enforce=${ENFORCE:-?} - should be 1"; fi

if sh_ 'ip addr show wlan0' | grep -q 'inet '; then
  ok "wlan0 has an address"
else
  bad "wlan0 has no inet address"
fi

WIFI=$(sh_ 'dumpsys wifi | grep mWifiInfo | head -1')
FREQ=$(printf '%s' "$WIFI" | grep -oE 'Frequency: [0-9]+' | head -1)
LINK=$(printf '%s' "$WIFI" | grep -oE 'Link speed: [0-9]+Mbps' | head -1)
RSSI=$(printf '%s' "$WIFI" | grep -oE 'RSSI: -[0-9]+' | head -1)
if printf '%s' "$FREQ" | grep -q '5200'; then
  ok "Wi-Fi ${FREQ#Frequency: } MHz  ${LINK#Link speed: }  ${RSSI#RSSI: }"
elif [ -n "$FREQ" ]; then
  bad "Wi-Fi on ${FREQ#Frequency: } MHz - 2.4 GHz, expect a slow stream"
else
  skip "Wi-Fi band not reported"
fi

UID_=$(su_ 'id')
case "$UID_" in
  *"uid=0"*) ok "root available (su -> uid=0)" ;;
  *)         bad "su not available - no root (${UID_:-empty})" ;;
esac

# --------------------------------------------------------------------------
section "7. Guardian (optional)"
ALLOW=$(su_ 'oculuspreferences --getc first_time_nux_allow_guardian')
DONE=$(su_ 'oculuspreferences --getc first_time_nux_guardian_setup_complete')
if [ "$ALLOW" = "true" ]; then
  ok "first_time_nux_allow_guardian = true"
else
  skip "first_time_nux_allow_guardian = ${ALLOW:-<empty>} - see docs/06-guardian.md"
fi
if [ "$DONE" = "true" ]; then
  ok "first_time_nux_guardian_setup_complete = true"
else
  skip "guardian_setup_complete = ${DONE:-<empty>} - run scripts/guardian-setup.sh status"
fi

# --------------------------------------------------------------------------
printf '\n== summary\n'
printf '  ok: %d   fail: %d   skipped: %d\n' "$OK" "$BAD" "$SKIP"
if [ "$BAD" -eq 0 ]; then
  printf '  Look good. See docs/09-verification.md for what each check proves.\n'
else
  printf '  See docs/10-troubleshooting.md for the failing checks.\n'
fi
[ "$BAD" -eq 0 ] || exit 1
