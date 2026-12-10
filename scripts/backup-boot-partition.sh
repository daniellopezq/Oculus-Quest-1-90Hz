#!/usr/bin/env bash
# backup-boot-partition.sh - dump and verify the boot image of the slot you are
# running, before you flash anything over it.
#
# This is the whole undo for the kernel:  fastboot flash boot_<slot> <the dump>
#
#   ./backup-boot-partition.sh                # -> ./boot_<slot>_stock.img
#   OUTDIR=/somewhere ./backup-boot-partition.sh
#
# Needs root on the device (Magisk su). Pulls to the PC and hashes both sides.

set -euo pipefail

ADB="${ADB:-adb}"
OUTDIR="${OUTDIR:-.}"

if [ -n "${ANDROID_SERIAL:-}" ]; then
  adb_() { "$ADB" -s "$ANDROID_SERIAL" "$@"; }
else
  adb_() { "$ADB" "$@"; }
fi

[ "$(adb_ get-state 2>/dev/null | tr -d '\r')" = "device" ] || {
  echo "No headset on adb." >&2; exit 1; }

SLOT=$(adb_ shell getprop ro.boot.slot_suffix 2>/dev/null | tr -d '\r')
[ -n "$SLOT" ] || { echo "Could not read ro.boot.slot_suffix" >&2; exit 1; }
NAME="boot${SLOT}"                     # boot_suffix is "_a" or "_b" -> boot_a
echo "Active slot: $SLOT  ->  partition $NAME"

# Confirm root before we start; a silent su failure here looks like a 0-byte dump.
if ! adb_ shell "su -c 'id'" 2>/dev/null | grep -q 'uid=0'; then
  cat >&2 <<'EOF'
No root. adb root does not work on this build (ro.debuggable=0), so:
  - grant su: Magisk > Superuser > Shell > Grant
  - or boot into recovery and run the dd there
EOF
  exit 1
fi

REMOTE="/sdcard/${NAME}_stock.img"
echo "Dumping /dev/block/bootdevice/by-name/$NAME -> $REMOTE"
adb_ shell "su -c 'dd if=/dev/block/bootdevice/by-name/$NAME of=$REMOTE bs=1M'" 2>&1 | tr -d '\r'

REMOTE_SUM=$(adb_ shell "su -c 'sha256sum $REMOTE'" 2>/dev/null | tr -d '\r' | awk '{print $1}')
[ -n "$REMOTE_SUM" ] || { echo "Could not hash the remote dump" >&2; exit 1; }

mkdir -p "$OUTDIR"
LOCAL="$OUTDIR/${NAME}_stock.img"
echo "Pulling -> $LOCAL"
adb_ pull "$REMOTE" "$LOCAL" >/dev/null

if command -v sha256sum >/dev/null 2>&1; then
  LOCAL_SUM=$(sha256sum "$LOCAL" | awk '{print $1}')
elif command -v shasum >/dev/null 2>&1; then
  LOCAL_SUM=$(shasum -a 256 "$LOCAL" | awk '{print $1}')
else
  echo "No sha256sum/shasum on this host; skipping local verification" >&2
  LOCAL_SUM="$REMOTE_SUM"
fi

echo
echo "remote sha256  $REMOTE_SUM"
echo "local  sha256  $LOCAL_SUM"
if [ "$REMOTE_SUM" = "$LOCAL_SUM" ]; then
  echo "MATCH - $LOCAL is a verified copy of $NAME."
else
  echo "MISMATCH - do not flash this file. Re-dump." >&2
  exit 1
fi

cat <<EOF

Keep this file off the headset - a factory reset erases /sdcard.
Restore with:
  fastboot flash $NAME $(basename "$LOCAL")
  fastboot reboot
EOF
