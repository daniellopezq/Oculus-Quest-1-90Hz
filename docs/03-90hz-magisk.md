# 3a. 90 Hz — retimed kernel image + Magisk module

This is the path that was used here. It changes the **device tree in `boot.img`**
and patches the userspace rate gates **in place** with a Magisk module. `/system`
is never written, dm-verity keeps enforcing, and `/data` stays encrypted.

The cost is provenance: the `boot.img` and module are community builds, not
something you can compile from a public tree today. Read
[Caveats](#caveats) before committing.

## What you need

| File | What it is |
| --- | --- |
| `q1_90hz-boot.img` | Stock Meta kernel `4.4.205-perf+` with **only the DTB retimed**, plus a Magisk patch (`KEEPVERITY=true`, `KEEPFORCEENCRYPT=true`) |
| `q1_90hz-v4.2.zip` | The `vd90hz` Magisk module — patches the composer HAL, `VrDriver.apk`, `libxrspdhelper.so`, `device_props.json`, and Virtual Desktop's AOT image |

Both are distributed through the Quest modding community (the module is by
**Juspertinry**). They are deliberately **not** mirrored in this repository —
see [NOTICE.md](../NOTICE.md). Get them from the source, and check what you got
before flashing it:

```sh
# sanity-check the image is what you think it is
fastboot boot --help >/dev/null 2>&1   # just confirming fastboot works
sha256sum q1_90hz-boot.img             # compare against what the source published
unzip -l q1_90hz-v4.2.zip              # expect module.prop, customize.sh, service.sh, system/...
unzip -p q1_90hz-v4.2.zip module.prop
# expect: id=vd90hz, version=v4.2, author=Juspertinry
```

## Step 1 — Test the image without writing anything

This is the nicest property of the whole procedure, and you should not skip it.
`fastboot boot` loads the image into RAM and boots it once. **Nothing is
written.**

```sh
adb reboot bootloader
# headset now shows "USB Update Mode" and nothing else
fastboot boot q1_90hz-boot.img
```

Once it is up:

```sh
adb wait-for-device
adb shell dumpsys display | grep -oE 'fps=[0-9.]+' | sort -u
```

- `fps=90.0` (a single mode) — your panel accepts the retime and the image is
  good. Continue.
- `fps=72.00001` — the panel/DTB combination did not take. **Stop here.** You
  have risked nothing and written nothing. This is most likely the AUO panel
  node, which these images leave at 72.

Reboot and you are back on stock, untouched.

## Step 2 — Flash it

Confirm which slot you actually boot from before writing:

```sh
adb reboot bootloader
fastboot getvar current-slot
```

Then flash the slot you boot from — `boot_b` for most headsets:

```sh
fastboot flash boot_b q1_90hz-boot.img
fastboot reboot
```

Because the image is Magisk-patched, you come up **rooted** with verity and
force-encryption still on. There is no separate root step.

> If you tested on the inactive slot with a different approach, remember: `boot`
> is per-slot. A flash to `boot_a` does nothing for a headset that boots `b`.

## Step 3 — Back up stock, now that you have root

You could not read partitions before the unlock. Now you can:

```sh
adb shell su -c "dd if=/dev/block/bootdevice/by-name/boot_a of=/sdcard/boot_a_stock.img bs=1M"
adb pull /sdcard/boot_a_stock.img
```

That one file is your entire undo for the kernel half — see
[10. Reverting](11-revert.md). Keep it somewhere that is not `/sdcard`, because
the next factory reset erases it.

Use [`scripts/backup-boot-partition.sh`](../scripts/backup-boot-partition.sh)
if you would rather automate the read-back and verification.

## Step 4 — Install the module

Open the Magisk app **once** before this, so it downloads its full APK and
initialises. Then:

```sh
adb push q1_90hz-v4.2.zip /sdcard/
adb shell su -c "magisk --install-module /sdcard/q1_90hz-v4.2.zip"
adb reboot
```

You should see all four stages report applied:

```
- device_props.json
- composer HAL
- VrDriver
- xrspd timings gate
  8 applied, 0 already patched
```

`8 applied, 0 already patched` is the healthy result. Anything reported as
*skipped* or *failed* means the module did not recognise something on your
build — and the module aborts rather than half-applying.

> **The Magisk superuser prompt is invisible in VR.** It does launch, routed to
> a VR desktop panel, but it is easy to miss and times out into a silent deny —
> after which `su` returns instantly with nothing and every later request is
> denied. If that happens, either find the panel and hit Grant, or pre-grant it:
> **Magisk → Superuser → Shell → Grant**. Or avoid `su` entirely and use
> **Magisk → Modules → Install from storage**, which runs with the app's own
> already-granted root. See
> [Troubleshooting](10-troubleshooting.md#the-magisk-superuser-prompt-is-invisible).

## Step 5 — Verify

```sh
adb shell getprop debug.oculus.refreshRate          # expect: 90
adb shell su -c "tail /data/adb/q1_90hz.log"        # expect: panel clock resynced for 90
adb shell "logcat -d | grep -oE 'FPS=[0-9]+/[0-9]+' | sort | uniq -c"
```

The log line that matters is `panel clock resynced for 90`. If instead you see
`panel clock resync did not take, sleep and wake once`, the module could not
correct the panel clock automatically — sleep and wake the headset once and it
will settle. If it says `panel off, skipping clock resync`, the headset was not
being worn at boot; the resync runs at boot only, so reboot with the headset on.

Full verification, including proving it is not just a property, is in
[8. Verification](09-verification.md).

## What each piece actually does

**The boot image** retimes the panel in the DTB: `qcom,mdss-dsi-panel-framerate`,
`max-refresh-rate`, and the DSI timing bytes, scaled by roughly 1.67× (72 → 120
worth of timing headroom). The kernel is Meta's stock `4.4.205-perf+`; only the
device tree changed, which is why verity still passes.

**The module** fixes the three userspace gates that the kernel alone cannot:

- **Composer HAL** — the real source of the rate list. Both constructors carry
  a `{72,60}` pair as a 64-bit immediate; the module rewrites them to `{90,72}`.
- **`VrDriver.apk`** — `libvrapiimpl` validates requested rates against its own
  vector, so new rates get offered and then refused. One branch flip.
- **`libxrspdhelper.so`** — xrspd drops every rate it has no timing entry for.
  Feeding it `{120,90}` with both dropped gives a **black screen**, not an
  error. The patch turns the match arm into an unconditional branch.
- **`device_props.json`** — adds `force_refresh_rate`, sets
  `device_default_refresh_rate`.
- **Virtual Desktop** — backs up and patches its AOT image, which has its own
  rate assumption.
- **`service.sh`** — sets `debug.oculus.refreshRate`, `debug.sf.refresh_rate`,
  `debug.oculus.allRefreshRates`, and the `min/peak_refresh_rate` settings after
  boot, then resyncs the panel clock by comparing `dynamic_bitclk / 6` against
  `pclk0_clk_src/rate` and toggling fb blank if they disagree. That is why you
  do not have to sleep/wake the headset by hand.

Every patch is gated on the stock build and refuses to touch anything it does
not recognise. Removing the module reverts the userspace half completely; the
`uninstall.sh` in the zip restores Virtual Desktop's original AOT image from the
module's own backup.

## Caveats

These are the honest ones, and they are the reason 3b exists.

- **The `boot.img` is a prebuilt binary from a community channel, and the kernel
  source repositories that produced it are no longer available.** What can be
  established: it is a stock Meta kernel with only the DTB changed, verity and
  force-encryption flags preserved, and the Magisk patch is standard. That is
  good evidence, not a proof. If that distinction matters to you, use
  [3b](04-90hz-system-partition.md), whose kernel and device tree are public.
- **Panel variant matters.** The image carries 90 Hz for the Samsung
  (`lightman`) panel node and leaves the AUO node at 72. `fastboot boot` tells
  you which you have before you commit to anything.
- **90 Hz is outside the panel's specification.** Monitor temperature — 38 °C
  was normal under load in testing — and expect reduced battery life.
- **Per-app behaviour varies.** Some apps still cap themselves at 72 internally;
  the module cannot force an app's own render loop.

## Continue

- Verify properly: [8. Verification](09-verification.md)
- Make it accountless: [4. Accountless setup](05-accountless.md)
- Something broke: [9. Troubleshooting](10-troubleshooting.md)
