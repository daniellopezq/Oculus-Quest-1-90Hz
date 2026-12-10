# 8. Launchers, streaming and quality-of-life

The 90 Hz and accountless work gets the headset running. This is what makes it
pleasant, plus a record of what was tried and did not work — so you do not
repeat it.

## Launching: what actually works

The obvious idea is a custom launcher. All three attempts failed on v50:

| Launcher | Result |
| --- | --- |
| **Lightning Launcher** (`com.threethan.launcher`) | `targetSdk 37`; never renders on this build. Removed. |
| **QuestAppLauncher** (`aaa.QuestAppLauncher.App`, v0.11.1) | Installs, then hangs on its loading screen. Unusable as a boot destination. Removed. |
| **vrshell panel deep links** | The shell has no panel deep links to exploit. |

**The practical answer is autostart.** A tiny Magisk module starts Steam Link
shortly after boot:

```sh
# module service.sh, in essence
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done
sleep 12
am start -n com.valvesoftware.steamlinkvr/com.valvesoftware.steamlink.SteamLinkQ1
```

The 12 s delay is not superstition — starting before the boot settles gets the
activity killed.

> **It only sticks if you are wearing the headset at boot.** VR apps exit when
> nobody is wearing the headset; the process dies with no crash and no logcat
> error. If you boot with the headset on the desk, launch Steam Link manually
> once you put it on. This also explains a "did the slot toggle break Steam
> Link?" scare that turned out to be an off-head headset.

## Steam Link VR on Quest 1

Valve's client refuses the Quest 1 or launches into the wrong display. Use
`quest1_patcher.py` from
[`MisterAnderson91/quest1-steamlink-patcher`](https://misteranderson91.github.io/quest1-steamlink-patcher/)
(MIT). It takes the APK **from your own SteamVR install** and patches three
things without modifying Valve's code:

1. **Supported devices** — the Quest 1 runtime aborts on device names it does
   not know (`Unknown device to support: quest3`), so the manifest's
   `com.oculus.supportedDevices` list is cut down to names it knows.
2. **Display 0** — the Quest 1 leaves the VR activity on the 2D panel's virtual
   display, so it never gets the screen. A small added class,
   `com.valvesoftware.steamlink.SteamLinkQ1`, launches the VR activity on
   display 0, and the manifest's launcher activity points at it.
3. **Quest 1 identity** — SteamVR then sees "Oculus Quest" and Quest 1 Touch
   controllers instead of "unknown" and Quest 2.

It signs with the project's public key so updates install in place, and needs
only Python 3.8+ (standard library) — if `adb` is missing it downloads Google's
platform-tools and checks the published checksum.

**SteamVR updates replace the APK.** After any SteamVR update, re-run the
patcher and reinstall.

### Wired streaming is not enabled

Steam Link calls `svc usb setFunctions ncm`, which stock Quest 1 rejects with
`Invalid usb function ncm` — its USB stack does not expose NCM. That is the
wired-streaming gap the patcher project's `q1_steamlink_usb.zip` Magisk module
fills. **Wireless works regardless**, and is what was used.

## ALVR

- Client `20.14.1` installs and runs; the streamer was downloaded but **the
  setup was never actually tested**.
- Note the official client is *not* the 90 Hz-patched build. For that, see the
  Actions artifact of
  [`n0tmast3r/alvr-quest1-90hz-builder`](https://github.com/n0tmast3r/alvr-quest1-90hz-builder).

## Root-level extras

**Zygisk** — needed by LSPosed:

```sh
adb shell su -c "magisk --sqlite \"INSERT OR REPLACE INTO settings (key, value) VALUES ('zygisk','1')\""
adb shell su -c "magisk --sqlite \"select * from settings\""
```

**LSPosed** — `LSPosed-zygisk.zip` installed as a Magisk module, plus the
manager APK installed manually (it does not self-install):

```sh
adb shell su -c "magisk --install-module /sdcard/LSPosed-zygisk.zip"
adb install lsposed-manager.apk
```

LSPosed v1.9.2 (7024) runs, but **no Xposed modules were kept active** — the
accountless dock work made `QuestEnhancer` redundant.

**QuestEnhancer** (`Anonymous941/QuestEnhancer`) — an Xposed QoL module for v50.
Installed, then retired once the SystemUX patch covered the same ground. Worth
knowing about if you want LSPosed to earn its keep.

## Wi-Fi ADB that survives reboots

Very convenient, mildly risky:

```sh
adb shell su -c "setprop persist.adb.tcp.port 5555"
# then, from the PC:
adb connect <headset-ip>:5555
```

Verified working after a reboot with no USB attached.

**Trade-off:** `adbd` now listens on the LAN whenever Wi-Fi is up. It still
requires your host's key, but it is a remote debug port that you did not have
before. Undo:

```sh
adb shell su -c "setprop persist.adb.tcp.port \"\""
```

The IP is DHCP and moves between sessions. If you rely on a desktop shortcut, a
DHCP reservation is the fix — otherwise `adb connect` breaks silently.

## Wi-Fi latency knobs

Runtime only; they reset on reboot:

```sh
adb shell su -c "cmd wifi force-low-latency-mode enabled"
adb shell su -c "cmd wifi force-hi-perf-mode enabled"
```

## SteamVR / Steam Link settings that mattered

Under **SteamVR → Settings → Steam Link**:

| Setting | Value used | Note |
| --- | --- | --- |
| Target Bandwidth | Manual **220 Mbps** | Too high for a Quest 1 link — start at **120** and raise only while `Stale` stays 0 |
| Encoded Video Size | Auto | |
| Encryption | Off | LAN only, plaintext |
| Sharpen (FidelityFX CAS) | Off | Worth switching **On** |
| Enable QoS | Off | Worth switching **On** |
| Show Debug Graph | Off | |
| Allow Multiple Links | On | |

**Resolution:** 2048 × 2048 initially, Auto = 2368 × 2368 per eye. Native panel
resolution is 1440 × 1600, so both are supersampling — 1.8× and 2.4× native
pixels respectively. That headroom is what eats the 90 Hz budget; if `Stale`
climbs, drop resolution before anything else.

## Panel and build details worth having

```sh
adb shell getprop ro.boot.panel_type        # e.g. 1TJ350 — varies by unit
adb shell getprop ro.build.fingerprint
```

`ro.boot.panel_type` tells you which panel node you have — the same distinction
that decides whether 90 Hz is even possible for you (see
[3a](03-90hz-magisk.md#caveats)).

## Continue

- [9. Verification](09-verification.md)
- [10. Troubleshooting](10-troubleshooting.md)
