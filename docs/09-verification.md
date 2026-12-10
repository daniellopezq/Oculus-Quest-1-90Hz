# 9. Verification

The point of this section is to distinguish **"a property says 90"** from
**"the panel is actually running at 90 and you are seeing unique frames"**.
Those are very different claims, and only the second one matters.

Run [`scripts/verify-90hz.sh`](../scripts/verify-90hz.sh) (or
[`.ps1`](../scripts/verify-90hz.ps1)) for all of it at once, or the commands
below individually.

## Level 1 — the property is set

```sh
adb shell getprop debug.oculus.refreshRate
# expect: 90
```

Necessary, and almost worthless on its own. Anyone can set a property.

## Level 2 — the display reports a single 90 Hz mode

```sh
adb shell dumpsys display | grep -oE 'fps=[0-9.]+' | sort -u
```

- **Healthy:** `fps=90.0` — one mode, 60 and 72 gone.
- **Stock:** `fps=60.0`, `fps=72.00001` — two modes.
- **Half-patched:** 90 appears in the list but 72 is still the active mode.

This is the first check that proves the panel timings were retimed, because
`fps` comes from the display HAL's mode list, not from a property.

## Level 3 — the panel pixel clock agrees with the composer

This is the hardware-level proof, and the check most people skip.

```sh
adb shell su -c "cat /sys/kernel/debug/clk/pclk0_clk_src/rate"
adb shell "cat /sys/class/graphics/fb0/dynamic_bitclk"
```

Expected at 90 Hz:

| | |
| --- | --- |
| `pclk0_clk_src/rate` | `133005600` Hz |
| `dynamic_bitclk` | `798033600` Hz |
| `798033600 / 6` | `133005600` — **exact match** |

The `/6` is the DSI lane-to-pixel ratio for this panel. **An exact match means
the panel is being driven at the rate the composer believes it is driving.**

If these disagree, you will see tearing or a sliced image, and the module's
boot-time resync either fixed it or logged that it could not. That is why this
check matters: the resync's whole job is making these two numbers equal.

## Level 4 — the module agrees

```sh
adb shell su -c "tail /data/adb/q1_90hz.log"
```

- `panel clock resynced for 90` — done, no action needed.
- `panel clock already correct` — nothing to do.
- `panel clock resync did not take, sleep and wake once` — sleep and wake the
  headset; it will settle.
- `panel off, skipping clock resync` — the headset was not being worn at boot.
  The resync runs at boot only, so reboot with the headset on.

## Level 5 — real frames, not reprojection

This is the only metric that proves you are *seeing* 90 Hz rather than the
compositor presenting the same frame twice.

```sh
adb shell "logcat -d | grep -oE 'FPS=[0-9]+/[0-9]+' | sort | uniq -c"
```

Steady state, one minute of Steam Link VR:

```
59 × FPS=90/90
 1 × FPS=91/90
 0 × below 90
```

And the line that actually decides it:

```
TW=5.32ms  App=5.29ms  CPU&GPU=6.47ms  (budget 11.1ms)  Temp=38.0C
Tear=0   Stale=0
```

**`Stale` is the metric that matters.** `FPS=90/90` only means the compositor
is presenting at panel rate. Stale frames are reused or reprojected frames —
`Stale=0` across samples is the proof you are seeing 90 *unique* frames. `Tear=0`
is the second one; tearing means the pixel clock resync did not hold.

A healthy result looked like: `Stale=0` on 9 of 10 samples, `1` on the tenth.

## Level 6 — the system is still sane

It is easy to "win" 90 Hz by breaking something else. Check that you did not:

```sh
adb shell "cat /sys/fs/selinux/enforce"        # expect: 1
adb shell "ip addr show wlan0"                 # expect: a real inet address
adb shell "su -c id"                           # expect: uid=0(root)
adb shell "dumpsys wifi | grep mWifiInfo"      # expect: 5200 MHz band
```

| Check | Healthy | Broken |
| --- | --- | --- |
| SELinux | `1` (enforcing) | `0` — you disabled it, or a patch did |
| `wlan0` | has `inet` | no address — the SELinux allow rule is missing (path 3b) |
| `su -c id` | `uid=0(root)` | `su: not found` — no Magisk, or you flashed a non-rooted boot |
| Wi-Fi band | `5200 MHz`, RSSI ≈ -51, ~468 Mbps PHY | `2432 MHz`, ~27 Mbps — it fell back to 2.4 GHz |

The 2.4 GHz case is worth calling out: the headset will happily park on 2.4 GHz
on a band-steered SSID and give you a 27 Mbps receive link. That is not a 90 Hz
problem, it is a bitrate problem, and it looks identical from inside the
headset. See [Troubleshooting](10-troubleshooting.md#it-works-but-streams-badly).

## Guardian (if you applied it)

```sh
adb shell su -c "oculuspreferences --getc first_time_nux_allow_guardian"
adb shell su -c "oculuspreferences --getc first_time_nux_guardian_setup_complete"
```

Both `true`. Then the mode query in
[6. Guardian setup](06-guardian.md#verify-it-worked) — `"mode":"room_scale"` and
flags `SYSTEM_ROOM_SCALE_ACTIVE, SYSTEM_GUARDIAN_VALID`.

Indirect confirmation from PCVR: SteamVR's play area should match the room you
drew (2.99 × 0.92 m in the tested room) rather than the 1.20 × 1.20 m default an
un-Guardianed headset sends.

## A/B slot state

Worth recording, because it is also your revert path:

```sh
adb shell getprop ro.boot.slot_suffix       # _b = 90 Hz slot in the tested setup
```

| | Slot `a` (stock) | Slot `b` (90 Hz) |
| --- | --- | --- |
| `ro.boot.slot_suffix` | `_a` | `_b` |
| `debug.oculus.refreshRate` | unset | `90` |
| Display modes | `60.0`, `72.00001` | single `fps=90.0` |
| `su` | not found | root + all modules |

`/data` is shared between slots, which is why the accountless setup survives a
trip to stock and back. See [11. Reverting](11-revert.md).

## Quick one-liner

If you only run one command, run this and read the shape of the answer:

```sh
adb shell "getprop debug.oculus.refreshRate; dumpsys display | grep -oE 'fps=[0-9.]+' | sort -u"
# healthy: 90 \n fps=90.0
```

Two lines, one mode. Anything else, work down the list above.

## Continue

- [10. Troubleshooting](10-troubleshooting.md)
- [11. Reverting](11-revert.md)
