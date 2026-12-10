# 3b. 90 Hz — OrangeFox recovery + system partition patch

The public alternative, from
[`TheCez/quest1-90hz-orangefox`](https://github.com/TheCez/quest1-90hz-orangefox).
It is a **system-partition** patch rather than a Magisk-module workaround: one
`boot.img` that boots stock Android normally and OrangeFox recovery on
**Volume Up + Power**, plus a flashable zip that unlocks genuine 90 Hz while
leaving SELinux **enforcing**.

Choose this path if you want to be able to audit what you flashed. Its kernel
and device tree are public:

- [`quest1-monterey-kernel`](https://github.com/TheCez/quest1-monterey-kernel) —
  dual-boot handoff, true-90 Hz panel timing
- [`quest1-monterey-devicetree`](https://github.com/TheCez/quest1-monterey-devicetree) —
  OrangeFox device tree, VR stereo fix, hardware-button nav, decrypt fix

The trade-offs, stated up front:

- **`/system` is modified**, and file-based encryption has to be **disabled**.
- **`/data` is erased** by a required factory reset — on top of the wipe the
  unlock already did.
- Verity and SELinux stay enforcing, and Wi-Fi keeps working (the zip adds the
  SELinux allow rule that would otherwise break it).

## Downloads

All four from the project's releases page, not from mirrors:

| File | Flash with |
| --- | --- |
| `quest1_90hz_boot.img` | `fastboot` |
| `quest1_true90hz.zip` | OrangeFox recovery |
| `disable_fbe_fstab_monterey.zip` | OrangeFox recovery — **required**, see below |
| `Magisk-v30.7.zip` | OrangeFox recovery — optional, for root |

## Pre-flight

```sh
adb shell getprop ro.build.version.incremental   # must be 49845030443200410
fastboot getvar current-slot                      # note a or b — this is your ACTIVE slot
```

If the build does not match, the zips' own safety checks make them abort
cleanly without changing anything. Not dangerous — just nothing happens.

Whatever `current-slot` prints *now, before you touch anything*, is your
**active** slot. The other one is **inactive**. Part 1 always targets the
inactive slot first, whichever letter that turns out to be.

## OrangeFox has no touchscreen

The Quest 1 has no touch panel, so this recovery build has a hardware-button
navigation mode.

**Toggle it:** hold **Volume Up + Volume Down** together for ~3 seconds. A
highlight box appears around the focused element when it is on.

**Navigate:** Volume Up / Down move focus, **Power** selects.

**Sliders** (the swipe-to-confirm on installs and wipes) need three steps:

1. Focus the slider — boundary is **red**, focused but not armed.
2. Press **Power** — boundary turns **green**, now armed.
3. Press **Volume Up** three times to swipe it across.
4. Press **Power** again to release.

Getting this wrong is the usual reason a flash "did nothing" — the slider was
never armed.

## Part 1 — Test on the inactive slot

The inactive slot is not what you boot day to day, so testing here cannot break
normal use. Substitute your *inactive* letter for `<x>`:

```sh
adb reboot bootloader
fastboot getvar current-slot          # confirm the active slot again
fastboot --set-active=<x>
fastboot flash boot_<x> quest1_90hz_boot.img
```

Now test **both** boots:

1. **Recovery:** power off completely, power on holding **Volume Up + Power**.
   Should land in OrangeFox.
2. **Normal boot:** power off, power on with no buttons. The Meta logo should
   appear, at least blink, then continue into stock Android.

If either fails, **stop and do not touch the active slot.** The headset is
unaffected.

## Part 2 — Install on the active slot

Only after both tests pass.

```sh
adb reboot bootloader
fastboot --set-active=<active>
fastboot getvar current-slot          # confirm it matches
```

**Back up that slot's boot image first:**

```sh
adb reboot
adb root
adb shell dd if=/dev/block/bootdevice/by-name/boot_<active> of=/sdcard/boot_backup.img
adb pull /sdcard/boot_backup.img
```

If `adb root` refuses — *"cannot run as root in production builds"* — boot into
recovery (Volume Up + Power) and run the same `dd` there instead.

**Then flash:**

```sh
adb reboot bootloader
fastboot getvar current-slot          # still the active slot
fastboot flash boot_<active> quest1_90hz_boot.img
```

Boot into recovery and push the zips:

```sh
adb push quest1_true90hz.zip /sdcard/
adb push disable_fbe_fstab_monterey.zip /sdcard/
adb push Magisk-v30.7.zip /sdcard/            # optional
```

In OrangeFox, **in this order**:

1. **Install** → `quest1_true90hz.zip` → confirm.
2. **Install** → `disable_fbe_fstab_monterey.zip` → confirm. **Required.**
   Without it, stock Android's own encryption setup re-encrypts `/data` on the
   next boot, which undoes the point of the fstab patch.
3. **Wipe → Format Data / Factory Reset.** This is what actually removes the
   existing encryption footer from `/data` so the patched fstab sticks.
   **This erases everything on `/data`** — apps and saved data. Back up first if
   this is not a fresh setup.
4. Optionally **Install** → `Magisk-v30.7.zip`.

Reboot to system with a plain power-on (no buttons).

## Verify

```sh
adb shell "logcat -d | grep -oE 'FPS=[0-9]+/[0-9]+'"    # expect n/90
adb shell "cat /sys/fs/selinux/enforce"                  # expect 1
adb shell "ip addr show wlan0"                           # expect a real inet address
adb shell "su -c id"                                     # uid=0(root) if Magisk installed
```

The Wi-Fi check is not ceremony — the point of the SELinux allow rule in the
zip is that enforcing mode would otherwise break `wlan0`. If Wi-Fi is dead, the
allow rule did not apply.

## What the zips actually contain

**`quest1_true90hz.zip`** byte-patches the composer HAL, `VrDriver.apk`, and the
xrspd helper to unlock the 90 Hz rate; sets `device_props.json`; adds one
missing SELinux allow rule so Wi-Fi survives enforcing mode; and installs a
boot-time service that resyncs the panel's pixel clock so there is no
tearing/slicing and no manual sleep-and-wake.

**`disable_fbe_fstab_monterey.zip`** removes the `fileencryption=ice` flag from
the real `fstab.monterey` on whichever slot's system partition is active, so
vold stops setting up file-based encryption on `/data`. It only edits the
fstab — that is why Part 2 also requires the Factory Reset, which is what strips
the existing encryption footer so the patched fstab takes effect cleanly.

`/system` (and its fstab) is **per-slot**, so the decrypt fix has to be flashed
separately on each slot you use it on.

## If something goes wrong

```sh
adb reboot bootloader
fastboot getvar current-slot           # confirm it's your active slot
fastboot flash boot_<active> boot_backup.img
fastboot reboot
```

Nothing on the active slot is touched until Part 2, so a failed Part 1 test
leaves you on a completely stock headset.

## How this differs from 3a

| | 3a — kernel + Magisk module | 3b — this |
| --- | --- | --- |
| `/system` written | No | Yes |
| File-based encryption | Intact | Disabled (requires format) |
| dm-verity | Enforcing | Enforcing |
| Reversible without wipe | Yes | Backup restore, still no `/data` |
| Auditability | Community binary, no source | Public kernel + device tree |
| Extra | — | OrangeFox recovery, hardware-button nav |

## Continue

- Verify properly: [8. Verification](09-verification.md)
- Make it accountless: [4. Accountless setup](05-accountless.md)
- Revert: [10. Reverting](11-revert.md)
