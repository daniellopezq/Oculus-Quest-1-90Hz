# 5. Guardian setup after skipping the first-run NUX

This is the step that bites everyone who bypasses activation, and the symptom
does not point at the cause.

## The problem

Selecting Guardian in the headset menu does nothing. There is **no boundary at
all** — which is a safety hazard, not just an inconvenience.

Depending on how you look at it:

- The boundary never draws, or resets constantly.
- Floor height is wrong, so the world sits at knee level or floats.
- Steam Link sessions start in a 1.20 × 1.20 m default box that SteamVR does
  not even draw walls for.
- Anything asking for room-scale gets nonsense dimensions.

## The root cause

The shell (`com.oculus.vrshell`) refuses to run Guardian while its preference
`first_time_nux_allow_guardian` is `false`. Meta's first-time setup normally
switches it on — and [the accountless bypass](05-accountless.md) skipped
first-time setup, so it stayed `false`.

**The Guardian service itself is fine.** It sits in `SYSTEM_SETUP_ACTIVE`,
asking the shell every 10 seconds for permission, and the shell keeps answering
no. That is the loop you are watching.

The log line that marks the blocked state:

```
OverlayGuardianFlow::ParseShellUri IsRequestingActivation() = 0
```

Once every 10 s, forever. If you see that, this is your problem, and nothing
about the boundary or the guardian service needs repairing.

## The fix

Two commands. The first is needed **once**; the second is the one you re-run
whenever you want to redraw.

**Wear the headset first** — in Steam Link or Quest home, display active. The
setup flow draws in VR; broadcasting it with the headset on the desk spends the
intent invisibly.

```sh
# 5. allow Guardian to run despite the bypassed first-run setup (persists)
adb shell su -c "oculuspreferences --setc first_time_nux_allow_guardian true"

# 5. ask the shell to start the room-scale setup flow
adb shell su -c "am broadcast \
  -a com.oculus.vrshell.intent.action.GUARDIAN \
  -p com.oculus.vrshell \
  --es intent_data systemux://guardian/roomscale-setup \
  --es uri '' \
  --es intent_pkg com.valvesoftware.steamlinkvr \
  --ei guardian_action_type 0 \
  --es intent_cmd ''"
```

The normal Guardian screen appears: confirm the floor, draw the boundary,
confirm. **Steam Link drops to the background during setup and comes back by
itself** — that is expected, not a crash.

Or use the wrapper: [`scripts/guardian-setup.sh`](../scripts/guardian-setup.sh)
or [`scripts/guardian-setup.bat`](../scripts/guardian-setup.bat).

### What success looks like in logcat

```
GetShellGuardianState: INITIALIZING_DIALOGS
OverlayGuardianFlow::ParseShellUri IsRequestingActivation() = 1
OverlayGuardianFlow Activate
```

…followed by a `guardian_configurable` dialog in the headset.

### Other links the shell accepts

Same broadcast, different `intent_data`:

| Link | Effect |
| --- | --- |
| `systemux://guardian/roomscale-setup` | Draw a boundary (the main one) |
| `systemux://guardian/stationary-setup` | Standing / one-spot |
| `systemux://guardian/setup` | Generic setup entry |
| `systemux://guardian/switch-roomscale` | Room-scale switch |
| `systemux://dialog/guardian-adjust` | Adjust dialog |

Only `roomscale-setup` was exercised here. The others are untested — treat them
as leads, not instructions.

### `intent_pkg`

`--es intent_pkg com.valvesoftware.steamlinkvr` names the app whose play space
you are configuring. Use `com.oculus.vrshell` to configure for the home
environment instead.

## Verify it worked

Read the flags back:

```sh
adb shell su -c "oculuspreferences --getc first_time_nux_allow_guardian"
adb shell su -c "oculuspreferences --getc first_time_nux_guardian_setup_complete"
```

Both should be `true`. **The shell sets the second one itself** once setup
completes — if it is still false, the flow did not finish (most often because
the headset was not being worn).

Ask Guardian for its mode directly:

```sh
adb shell su -c "setprop persist.oculus.guardian_json_cmds_user_build 1"
adb shell su -c "am broadcast -a com.oculus.vrguardianservice.JsonCmdBroadcast --es cmd '{\"statusOutput\":true}'"
adb shell "logcat -d | grep statusOutput:"
```

- `"mode":"room_scale"` or `"stationary"` → a boundary exists.
- `"mode":"invalid"` → none.

The gate property **must be `1`**. With `true`, commands are logged
(`ProcessJsonCmd. numObjects: 1`) and silently ignored.

Expected flags after a good setup:

```
SYSTEM_ROOM_SCALE_ACTIVE, SYSTEM_GUARDIAN_VALID
```

And in SteamVR the play area should stop being the 1.20 × 1.20 m default — the
working setup produced **2.99 × 0.92 m**, matching the drawn room.

`scripts/guardian-setup.sh status` wraps the gate, the status broadcast and the grep.

## Redrawing in a new room

Wear the headset, run command 2 again (or the wrapper). No need to re-set the
flag.

## Undo

```sh
adb shell su -c "oculuspreferences --setc first_time_nux_allow_guardian false"
adb shell su -c "pm clear com.oculus.guardian"      # wipes the stored boundary
adb shell su -c "setprop persist.oculus.guardian_json_cmds_user_build ''"
```

## Things that do not work — do not spend time on these

- **SteamVR Room Setup.** Under Steam Link it only recentres and sets floor
  height (logged as `NotifyRoomSetupStep` → `ResetZeroPose`). It never offers
  Standing/Room-Scale tracing, because the headset is supposed to supply the
  boundary.
- **Guardian's `force_roomscale` debug command.** It *does* create a boundary —
  and it was gone again within about 90 seconds. Do not rely on it. It is useful
  for one thing: clearing a stuck `SYSTEM_SETUP_ACTIVE` state. See
  [the debug channel](#appendix-the-guardian-debug-channel).
- **The setup link without the flag.** The shell logs
  `Fast-forwarding to roomscale setup` and then does nothing at all. The flag is
  the gate; the intent is only the trigger.
- **OVR Advanced Settings proximity warnings.** They read the boundary once at
  startup and go stale after every recentre.

## Still unverified

Be honest with yourself about these:

- Whether the boundary and the flag **survive a reboot**. The config lives under
  `/data`, so they should unless `/data` is erased — but it was not tested.
- Whether Guardian **remembers each room**, or needs a redraw whenever the room
  changes.
- The `stationary-setup` link.

## If Guardian cannot be restored

There is a PC-side fallback that draws a boundary inside SteamVR only, with no
headset involvement: [6. SteamVR chaperone fallback](07-chaperone-fallback.md).
It is strictly worse — it gives no warning when you cross it — and it must be
turned off once the real Guardian works, because it overrides the headset's
bounds.

## Appendix: the Guardian debug channel

Diagnostics only; not needed for normal use. The Guardian service
(`com.oculus.guardian`, process `com.oculus.vrguardianservice`) listens for JSON
debug commands on a broadcast.

```sh
# Open the gate first. Value must be 1, not "true". Effective immediately, persists.
adb shell su -c "setprop persist.oculus.guardian_json_cmds_user_build 1"

# Create a room-scale boundary radius r metres around the headset.
# Wear it, be inside a VR app, stand in the centre. All three keys are required.
adb shell su -c "am broadcast -a com.oculus.vrguardianservice.JsonCmdBroadcast --es cmd '{\"automation\":{\"guardian\":{\"force_roomscale\":{\"height\":0.0,\"radius\":1.25,\"needs_verify\":false}}}}'"
```

On success: `ProcessJsonCmd: force_roomscale: CurrentAnchor: <uuid>`, flags move
to `SYSTEM_ROOM_SCALE_ACTIVE,SYSTEM_GUARDIAN_VISIBLE,SYSTEM_GUARDIAN_VALID`, and
Steam Link forwards the new bounds immediately (the play area went from the
1.20 m default to 1.56 × 1.56 m).

The meaning of `height` is unconfirmed; `0.0` worked. Other commands seen in
`libguardian.so` but untested: `force_stationary` (`location`, `height`,
`needs_verify`), `misc` with `resetGuardian` / `clearMapData`, `setFloorHeight`,
`guardian_paused`, `debugMenu`.

Rollback: `resetGuardian`, or `pm clear com.oculus.guardian` plus clearing the
gate property.

## How this was actually found

Worth recording, because it is how you would re-derive it:

- `Guardian.apk` and `VrShell.apk` were pulled off the headset and their strings
  and disassembled code read on a PC.
- The shell's library lists the preference names (`first_time_nux_allow_guardian`
  and friends) and the `systemux://guardian/...` setup links.
- Guardian's code shows the broadcast it uses to talk to the shell, including
  the field name `intent_data`.

That is the general technique for this headset: **the answer is almost always a
preference the bypassed OOBE would have set, plus an intent the shell already
knows how to handle.**

## Continue

- [6. SteamVR chaperone fallback](07-chaperone-fallback.md)
- [7. Launchers, streaming and quality-of-life](08-qol.md)
