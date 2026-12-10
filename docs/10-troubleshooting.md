# 10. Troubleshooting

The failures actually hit, in roughly the order they cost time. Each entry says
what it looks like and what it actually means.

---

## Windows sees `VID_2833&PID_0137` but adb sees nothing

That PID is the **XRSP** interface (Link), not ADB. Meta's `android_winusb.inf`
only maps `0086`, `0083&MI_01`, `0090`, `0081` — so Windows installs a driver for
the wrong interface and `adb devices` stays empty.

Fix: enable Developer Mode, wake the headset, and answer the **"Allow access to
data"** prompt inside the headset. ADB only appears after that. If it still does
not, bind the interface to WinUSB with [Zadig](https://zadig.akeo.ie/).

Remember the bootloader is a *third* device with its own binding, and in a
browser-based tool its own picker grant.

---

## `adb root` will never work

```
adbd cannot run as root in production builds
```

User build, `ro.debuggable=0`. There is no way around it. You need Magisk's
`su`, full stop. Which leads to the next one.

---

## The Magisk superuser prompt is invisible

The prompt *does* launch — `SuRequestActivity`, routed to a VR desktop panel —
but it is easy to miss and it **times out into a silent, remembered deny**. After
that, `su` returns instantly with nothing and every later request is denied.

Two fixes:

1. Find the panel and hit **Grant**.
2. Pre-grant it: **Magisk → Superuser → Shell → Grant**.

If it is already denying, stop fighting it: use **Magisk → Modules → Install
from storage**, which runs with the app's own already-granted root.

---

## `fastboot fetch` doesn't exist

```
Unable to get max-fetch-size
```

Not implemented in this ABL. There are no root-free partition dumps — which is
why [the unlock](02-unlock.md) has to happen before you can back anything up.

---

## Activation loop after the factory reset

This looks exactly like the account requirement and is not. Logcat:

```
DeviceAuthenticator: Unable to resolve graph.facebook-hardware.com
```

The headset had no Wi-Fi and its clock was stuck at the build date. Get it
online, let NTP settle, and it proceeds.

The genuinely account-shaped problem is separate: Meta has an open investigation
titled *"Quest 1 Pairing Failure Across Multiple Setup Methods"*
([link](https://developers.meta.com/vr/support/investigations/1197537128987080/)).
If you are stuck at "continue in the Meta app", that is the documented state and
there is no fix. Go accountless instead — [4. Accountless setup](05-accountless.md).

---

## A `shellenv` / Guardian `SYSTEM_SETUP_ACTIVE` loop

**Documentation gap, recorded honestly.** One session fought a loop between
`shellenv` and Guardian sitting in `SYSTEM_SETUP_ACTIVE`; the exact sequence that
broke it was never captured. If you hit this, record what you did — it was the
hardest-won step in the whole build.

What is known to help: the flag plus intent in
[6. Guardian setup](06-guardian.md), and Guardian's `force_roomscale` debug
command, which clears a stuck `SYSTEM_SETUP_ACTIVE` even though the boundary it
creates does not last.

---

## It works, but streams badly

Check the band first. The headset will happily park on **2432 MHz** with a
**27 Mbps** receive link on a band-steered SSID — same SSID on 2.4 and 5 GHz is a
coin flip.

```sh
adb shell "dumpsys wifi | grep mWifiInfo"
# want: Frequency: 5200, Link speed: ~468Mbps, RSSI: ~-51
```

Fix: give 5 GHz its own SSID, or forget/rejoin near the router. Then:

```sh
adb shell su -c "cmd wifi force-low-latency-mode enabled"
adb shell su -c "cmd wifi force-hi-perf-mode enabled"
```

If the band is fine, it is bitrate. Target Bandwidth at 220 Mbps is too high for
this link — start at 120 and raise only while `Stale` stays 0. See
[8. Quality-of-life](08-qol.md#steamvr--steam-link-settings-that-mattered).

---

## SteamVR errors 1000 and 108

```
SteamVR was unable to connect to the Oculus app
Headset Not Detected
```

Both mean **you launched SteamVR from the desktop.** It must be started *by the
Steam Link session from inside the headset*. Launched cold on the PC it looks
for a physical HMD and an Oculus runtime that no longer exists, and fails with
these two codes.

---

## Steam Link starts, then silently dies

**VR apps exit if nobody is wearing the headset.** Steam Link gets routed to a VR
panel, then the process dies with no crash and no logcat error.

So autostart only sticks if you are wearing the headset at boot. Otherwise launch
it manually once you put it on. This masquerades as a modding problem — a "did the
slot toggle break Steam Link?" scare was really just an off-head headset.

---

## `screencap` returns a white image

Expected. `screencap` only captures while the shell is rendering. When a VR app
owns the compositor you get white, not a screenshot. Use the headset's own capture
or nothing.

---

## 90 Hz did not take

Work down [9. Verification](09-verification.md) in order — but the fast triage:

| Symptom | Meaning |
| --- | --- |
| `fps=90.0` present, `debug.oculus.refreshRate` unset | Kernel/DTS is right, module or props missing |
| Property `90`, but `fps=72.00001` | Module did not apply; panel not retimed |
| 90 appears then falls back to 72 | The xrspd gate rejected it — the module's `libxrspdhelper.so` patch is the missing piece |
| **Black screen** after installing the module | Exactly the documented failure: `{120,90}` offered with no matching timing arm. Reinstall the module — a partially applied patch produces this |
| Tearing or sliced image | Panel clock resync did not hold; sleep and wake, then check the two clock values |
| 90 works, then 72 after a reboot | Module removed or disabled (`/data/adb/modules/.../disable`) |

If `fastboot boot q1_90hz-boot.img` never showed `fps=90.0` in the first place,
your panel variant is not supported by that image and you should have stopped
there. See [3a](03-90hz-magisk.md#caveats) — the Samsung (`lightman`) node is
retimed, the AUO node stays at 72.

---

## The SystemUX module broke the shell

```sh
adb shell su -c "touch /data/adb/modules/systemux_dock/disable"
adb reboot
```

**ADB keeps working even when the shell UI does not.** That is the property that
makes this safe to experiment with — you cannot lock yourself out of your own
headset this way. Delete the directory to uninstall.

If the module failed to *build*, note that every patch asserts its anchor occurs
exactly once, so a different SystemUX build fails loudly instead of producing a
subtly broken APK. See [`accountless/README.md`](../accountless/README.md).

---

## Guardian will not launch

That is not a bug, it is a missing flag. Go to
[6. Guardian setup](06-guardian.md) — the short version is
`first_time_nux_allow_guardian` is still `false`.

Symptom to confirm it: `OverlayGuardianFlow::ParseShellUri IsRequestingActivation() = 0`
repeating every 10 seconds.

---

## The boundary is in the wrong place, or a 1.2 m box

Three different causes, worth separating:

| Symptom | Cause |
| --- | --- |
| No boundary at all, ever | Guardian never ran — [6](06-guardian.md) |
| Boundary exists but sits in the wrong place | Nothing ties the origin to the room. Recentre from the same physical spot every session |
| SteamVR shows a 1.20 × 1.20 m box with no walls | The headset is sending the no-Guardian default; SteamVR does not draw walls for it |

The middle one is a permanent limitation of an accountless headset, not
something you can fix.

---

## Wired Steam Link crashes the USB helper

Steam Link calls `svc usb setFunctions ncm`; Quest 1's USB stack does not expose
NCM and rejects it (`Invalid usb function ncm`). **Wireless works regardless.**
The `q1_steamlink_usb.zip` Magisk module from the patcher project fills this gap.

---

## Continue

- [11. Reverting](11-revert.md)
- [12. Reference configuration](12-reference.md)
