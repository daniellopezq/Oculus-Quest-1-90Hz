# 2. Unlocking the bootloader

The Quest 1 bootloader is unlocked through **CVE-2021-1931**, a Qualcomm
boot-chain vulnerability. The published tooling does the same thing in the same
order:

1. root the running system (no unlock needed) via **ionstack**,
2. back up every partition on the *inactive* slot,
3. write an older, vulnerable `abl` to the inactive slot,
4. boot into that bootloader and send it a crafted payload over fastboot,
5. request the unlock token, reboot, and confirm the unlock from a *clean*
   bootloader,
6. clear the anti-rollback floor,
7. flash the backup back over the rolled-back slot,
8. erase userdata.

Two implementations exist. Pick one.

| | [QuestStack](https://github.com/starseed12345/QuestStack) | [WebUSB unlocker](https://quest1-unlock.skystate.ch/) |
| --- | --- | --- |
| Form | Windows `.exe`, packaged step machine | Browser tab, Chromium only |
| Install | Download and run | Nothing to install |
| Visibility | Logs each step | Shows each step and its gate |
| Requires | adb, fastboot | WebUSB, both driver bindings, ~70 MB in `/data/local/tmp` |

Both target the same downgrade build (`16476800119700000`, v29.0.0.66) and both
perform their backup and verification internally. The WebUSB tool is the one
whose source is public and inspectable; QuestStack is the one that is easier to
click through.

Either way, this is the step that **wipes the headset**. There is no way around
it.

## Before you run it

- Complete [1. Prerequisites](01-prerequisites.md). The build check matters:
  both tools refuse to run below `16476800119700000`, so a headset that is
  *already* downgraded is not a candidate.
- **Close everything that holds the USB interface.** `adb kill-server`, and quit
  SideQuest if you have it. On Windows, a stale `adb.exe` is the usual reason a
  browser tool cannot claim the device.
- Have the OTA zip ready anyway, even though the tool backs up the inactive
  slot. The backup only helps while the device still boots something.
- Know which slot is your daily driver `before` you start. The tools read it,
  but you should also see it yourself:

  ```sh
  fastboot getvar current-slot
  ```

  Most headsets run from `b`. Not all of them. Whatever that prints is your
  **active** slot; the other one is the **inactive** slot, and it is the only
  thing standing between a bad flash and a brick.

## What it should look like

The procedure is verbose by design, with typed confirmations on the steps that
overwrite things (`overwrite _b`, `boot _b`, `unlock 16476800119700000`). The
phrases are built from live device state so they cannot be guessed.

Two details worth understanding, because they look like failures and are not:

- **The unlock looks tentative, then becomes real.** The first lock-state read
  comes from a bootloader whose signature verification was just patched out in
  memory — it does not prove anything. The tool reboots the bootloader and asks
  again; only the second answer counts. A bootloader that claims unlocked while
  patched but shows locked after a clean boot is reported as exactly that.
- **`reboot-bootloader`, never `reboot-fastboot`.** The latter enters *fastbootd*,
  which runs in userspace and never executes the vulnerable `abl` path.

The headset screen says **"USB Update Mode"** while it is in fastboot. Nothing
else. If you are waiting for a menu, you are looking at the wrong thing.

## Confirm the unlock

This is the one check that matters, and it is cheap:

```sh
adb shell getprop ro.boot.flash.locked       # expect: 0
adb shell getprop ro.boot.verifiedbootstate  # expect: orange
```

`orange` is correct and permanent. `green` means the unlock did not take. A
`ro.boot.flash.locked` of `1` means it did not take either — do not proceed to
flashing.

The headset will have been factory reset, so the first boot is the activation
screen. That is the subject of [4. Accountless setup](05-accountless.md) — you
can go straight there, or continue to the 90 Hz work first and wipe once more
if the 90 Hz path you choose requires it (3b does).

## If it fails

- **`adb` cannot see the device in fastboot.** Expected — it is a different USB
  device. See the driver notes in [1. Prerequisites](01-prerequisites.md).
- **The overflow does not land.** It is not perfectly reliable. The tool leaves
  the device ready to retry; retrying against a bootloader whose command buffer
  was just overrun is not meaningful, so reboot first.
- **Nothing boots at all.** The bootloader should fall back to the untouched
  slot after its retry counter expires. If both slots are gone, the backup
  cannot help you: restoring it requires an adb shell. This is the scenario
  there is no recovery from.

Do not skip the inactive-slot test in the 90 Hz paths just because the unlock
worked. The unlock proves the bootloader is open, not that your next flash is
safe.
