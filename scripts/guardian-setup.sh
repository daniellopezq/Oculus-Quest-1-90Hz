#!/usr/bin/env bash
# guardian-setup.sh - start Meta's Guardian (boundary) setup on an accountless
# Quest 1, where the first-run NUX that normally does it was bypassed.
#
# See docs/06-guardian.md for why this works and what it does not fix.
#
#   ./guardian-setup.sh              # room-scale (draw a boundary)
#   ./guardian-setup.sh stationary   # standing / one-spot
#   ./guardian-setup.sh status       # ask Guardian for its current mode
#
# WEAR THE HEADSET before running. The setup flow draws in VR; if nobody is
# wearing it, the intent is spent and nothing appears.

set -uo pipefail

ADB="${ADB:-adb}"
PKG="${INTENT_PKG:-com.valvesoftware.steamlinkvr}"

if [ -n "${ANDROID_SERIAL:-}" ]; then
  adb_() { "$ADB" -s "$ANDROID_SERIAL" "$@"; }
else
  adb_() { "$ADB" "$@"; }
fi

# Run a command verbatim as root on the device.
#
# These commands contain empty arguments (--es uri '') and nested JSON quotes,
# which do not survive being nested through `adb shell` and `su -c '<cmd>'`.
# Base64 avoids the whole quoting problem: the command text is decoded on the
# device by the device's own shell, so every quote arrives exactly as written.
root_run() {
  local b64
  b64=$(printf '%s' "$1" | base64 | tr -d '\n')
  adb_ shell "su -c 'echo $b64 | base64 -d | sh'"
}

MODE="${1:-roomscale}"

case "$MODE" in
  roomscale)  LINK="systemux://guardian/roomscale-setup" ;;
  stationary) LINK="systemux://guardian/stationary-setup" ;;
  status)     LINK="" ;;
  *)
    echo "usage: $0 [roomscale|stationary|status]" >&2
    exit 2
    ;;
esac

echo "Checking the headset is reachable..."
if [ "$(adb_ get-state 2>/dev/null | tr -d '\r')" != "device" ]; then
  echo "No headset on adb. Connect it first: adb connect <ip>:5555" >&2
  exit 1
fi

if [ "$MODE" = "status" ]; then
  echo "Opening the debug gate and asking Guardian for its mode..."
  root_run "setprop persist.oculus.guardian_json_cmds_user_build 1"
  root_run "am broadcast -a com.oculus.vrguardianservice.JsonCmdBroadcast --es cmd '{\"statusOutput\":true}'"
  sleep 2
  adb_ shell "logcat -d | grep statusOutput: | tail -1"
  echo
  echo 'Look for "mode":"room_scale" or "stationary" (a boundary exists)'
  echo '        vs "mode":"invalid" (no boundary).'
  exit 0
fi

echo "1/2  allowing Guardian despite the bypassed first-run setup (once, persists)"
root_run "oculuspreferences --setc first_time_nux_allow_guardian true"

echo "2/2  asking vrshell to start ${LINK##*/}   (intent_pkg=$PKG)"
root_run "am broadcast -a com.oculus.vrshell.intent.action.GUARDIAN -p com.oculus.vrshell --es intent_data $LINK --es uri '' --es intent_pkg $PKG --ei guardian_action_type 0 --es intent_cmd ''"

cat <<'EOF'

Requested. In the headset: confirm the floor, draw the boundary, confirm.
Steam Link drops to the background during setup and comes back by itself.

  Verify with:  ./guardian-setup.sh status
  Undo:         oculuspreferences --setc first_time_nux_allow_guardian false
                pm clear com.oculus.guardian
EOF
