# 1. Prerequisites

Everything on this page is a *pre-flight check*. The point is to discover that
something is missing before the headset is wiped, not after.

## The device

| | |
| --- | --- |
| Model | Quest 1 (`monterey`), Snapdragon 835 / `msm8998` |
| Panel | 2880 × 1600, dual OLED, stock single mode `fps=72.00001` |
| Firmware | **v50, `49845030443200410`** — the final build, and the only one these patches target |
| Slot layout | A/B, `boot_a` / `boot_b`, each with its own `system` |

Confirm the build before anything else:

```sh
adb shell getprop ro.build.version.incremental
# expect: 49845030443200410
```

If it does not match, **stop**. The 90 Hz kernel image and the `vd90hz` module
are gated on this exact build; a mismatch means either a clean refusal or, for
hand-patched images, a boot loop. The OrangeFox path
([3b](04-90hz-system-partition.md)) has its own build checks and will abort
rather than damage anything, but it still will not apply.

Check the stock display mode — this is your "before" baseline, worth keeping:

```sh
adb shell dumpsys display | grep -oE 'fps=[0-9.]+' | sort -u
# expect: fps=72.00001
```

> v50 is the last firmware Meta shipped for the Quest 1, so there is no
> "upgrade to a newer build" option if you are behind. Get to v50 while you
> still have an account, or sideload the OTA.

## The host

- **ADB and fastboot** — SDK platform-tools is fine. Keep them updated; old
  `fastboot` builds mishandle slot arguments.
- **A data-capable USB-C cable.** Charge-only cables are the single most common
  cause of "it worked yesterday". The cable that shipped with the headset is a
  data cable; most phone cables in a drawer are not.
- **A port that does not renegotiate.** Hubs, docks, and front-panel headers
  cause mid-flash disconnects. Use a rear I/O port directly on the machine.
- **50%+ battery**, or the headset on a charger. A flash that loses power
  mid-`boot` write is how slots die.
- **~70 MB free in `/data/local/tmp`** if you use the WebUSB unlocker.

### Windows drivers

This is where most of the lost time goes, because ADB and fastboot are two
separate USB devices with two separate interface bindings.

1. Start with Meta's **Oculus ADB Drivers**
   (`developers.meta.com/horizon/downloads/package/oculus-adb-drivers/`).
2. If the headset appears in Device Manager but not to `adb`, the interface is
   probably not bound. Bind it to WinUSB with [Zadig](https://zadig.akeo.ie/).
3. **The bootloader is a different device again.** In fastboot the headset
   draws **"USB Update Mode"** on its own screen and nothing else — that string,
   not the Meta logo, is how you know the fastboot device is up. It needs its
   own driver binding, and in a browser-based tool its own picker grant.

See [Troubleshooting](10-troubleshooting.md#windows-sees-vid_2833pid_0137-but-adb-sees-nothing)
for the specific VID/PID trap.

## Developer Mode and ADB authorization

You need Developer Mode enabled and the headset to have accepted your machine's
ADB key.

```sh
adb devices
# expect: <serial>	device      not "unauthorized", not "offline"
```

If it says `unauthorized`, wake the headset, put it on, and accept the **"Allow
access to data"** prompt inside VR. The prompt is easy to miss if the headset is
asleep on the desk.

> Developer Mode normally requires a Meta account to toggle in the phone app.
> If you are already accountless, you are past this point — Developer Mode was
> enabled before the wipe, and the ADB key authorization survives it.

## Firmware archive — your real insurance

Take a full OTA zip of `49845030443200410` and keep it offline.

- Community archive: `cocaine.trade/Quest_firmware`
- Verify the checksum against what the archive publishes. The build used in
  this session was pinned to `7C1F75EC…5A8B6AAA`; confirm the full digest
  yourself rather than trusting a truncated one.

This matters because a sideloaded OTA from **USB Update Mode** restores
`system`, `vendor`, and `super` — the parts a `dd`-based backup will not save
you from. It does not restore `/data`, and it does not re-lock the bootloader.

## What you cannot back up yet

On a locked, unrooted headset:

- `adb root` fails — `adbd cannot run as root in production builds`
  (`ro.debuggable=0`).
- `dd` on `/dev/block/by-name/boot_b` is SELinux-denied without root.
- `fastboot fetch` is not implemented in this ABL — you get
  `Unable to get max-fetch-size`.

So there is no partition backup before the unlock. The unlock flow makes its own
backup of the inactive slot before it writes anything
([2. Unlocking](02-unlock.md)), and the OTA zip is the fallback for everything
else. Accept that ordering now rather than discovering it later.

## Checklist

- [ ] `ro.build.version.incremental` = `49845030443200410`
- [ ] Baseline `fps=72.00001` recorded
- [ ] `adb devices` shows `device`, not `unauthorized`
- [ ] Cable is data-capable, port is direct, battery ≥ 50%
- [ ] OTA zip for v50 downloaded and checksum-verified
- [ ] You have read [Risk](../README.md#risk) and can afford to lose the headset
