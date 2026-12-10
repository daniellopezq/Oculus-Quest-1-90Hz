# 10. Reverting

Three levels, in order of destructiveness. The first one is free and instant, and
is the reason an A/B device is pleasant to mod.

## Level 1 — the A/B toggle (non-destructive, instant)

If you set the headset up the way [3a](03-90hz-magisk.md) describes — stock boot
left on slot `a`, the 90 Hz image flashed to slot `b` — then switching slots *is*
the revert. `/data` is shared, so your accountless setup, apps and Guardian
config all survive the trip.

```sh
fastboot --set-active=a ; fastboot reboot    # stock 72 Hz, instantly
fastboot --set-active=b ; fastboot reboot    # back to 90 Hz
```

Nothing is flashed at any point. Verified both ways:

| | Slot `a` (stock) | Slot `b` (90 Hz) |
| --- | --- | --- |
| `ro.boot.slot_suffix` | `_a` | `_b` |
| `debug.oculus.refreshRate` | unset | `90` |
| Display modes | `60.0`, `72.00001` | single `fps=90.0` |
| `su` | not found (no Magisk) | root + all modules |

Slot `a`'s boot image was byte-identical to the `boot_a_stock.img` dump, and
`/data` was confirmed shared across the toggle — `user_setup_complete=1`,
`device_provisioned=1`, `firsttimenux` still disabled. **The accountless setup
survives a trip to stock.**

This is also your diagnostic: if something is broken, does it still break on
slot `a`? If not, it is your modding, not your headset.

### If slot `a` will not boot

Force off (hold power ~10 s), then **Volume Down + Power** for USB Update Mode,
then:

```sh
fastboot --set-active=b
fastboot reboot
```

You are back on the slot that boots.

## Level 2 — remove the userspace half

Magisk modules only; no flashing:

```sh
adb shell su -c "magisk --remove-module systemux_dock"
adb shell su -c "magisk --remove-module steamlink_autostart"
adb shell su -c "magisk --remove-module vd90hz"
adb reboot
```

Or disable one without uninstalling, which is faster for testing:

```sh
adb shell su -c "touch /data/adb/modules/vd90hz/disable"
adb reboot
```

Removing `vd90hz` reverts the composer HAL, `VrDriver.apk`, `libxrspdhelper.so`,
`device_props.json` and the boot-time clock resync. Its `uninstall.sh` also
restores Virtual Desktop's original AOT image from the module's own backup.

Removing `systemux_dock` reverts the dock and OCMS shim completely.

## Level 3 — put the kernel back

If you have the stock dump — and [3a step 3](03-90hz-magisk.md#step-3--back-up-stock-now-that-you-have-root)
is where you make it:

```sh
fastboot flash boot_b boot_a_stock.img
fastboot reboot
```

This is why that dump exists. It is the whole undo for the kernel half.
`fastboot flash boot_b boot_a_stock.img` on the slot that boots.

For the OrangeFox path ([3b](04-90hz-system-partition.md)), the equivalent is the
`boot_backup.img` you made before flashing — but note that path also modified
`/system` and disabled FBE, so a boot restore alone does not fully revert it.

## Level 4 — full stock (wipes)

Boot **USB Update Mode** and sideload the v50 OTA:

```sh
adb sideload q1_v50.zip
```

Verify the OTA's checksum first. This restores `system`, `vendor` and `super` —
the parts a `dd`-based boot backup cannot save you from. It does **not** restore
`/data`, and it does **not** re-lock the bootloader.

There is no supported re-lock. Once unlocked, `ro.boot.verifiedbootstate` stays
`orange` for the life of the device.

## Before you sell or give the headset away

```sh
# 10. remove modules (level 2), flash stock boot (level 3)
# 10. wipe user data
fastboot erase userdata
# or: Settings -> factory reset from the headset

# 10. clear the Wi-Fi ADB port if you enabled it
adb shell su -c "setprop persist.adb.tcp.port \"\""
```

The bootloader stays unlocked and that is not reversible. Be upfront about it —
`verifiedbootstate=orange` is the first thing a knowledgeable buyer will check.

## Undoing the accountless changes specifically

If you want the Meta account flow back (it will still need a working account and
an online headset):

```sh
adb shell pm enable com.oculus.firsttimenux
adb shell settings put secure user_setup_complete 0
adb shell settings put global device_provisioned 0
adb reboot
```

And the Guardian flag, if you want that reset too:

```sh
adb shell su -c "oculuspreferences --setc first_time_nux_allow_guardian false"
adb shell su -c "pm clear com.oculus.guardian"
```

## Continue

- [11. Reference configuration](12-reference.md)
- [12. Sources](13-sources.md)
