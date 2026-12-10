# Quest 1 — accountless + true 90 Hz

A field guide to taking the original **Oculus/Meta Quest 1** (`monterey`) off
Meta's account services and running its panel at a **real 90 Hz** instead of the
stock 72 Hz ceiling — with a working Guardian, PC VR over Steam Link, and the
launchers that turned out to be dead ends.

Both halves are documented because in practice they are one process: the
bootloader unlock that makes 90 Hz possible is also what removes the account
requirement, and neither is officially supported.

> **Status.** Everything here was performed end to end on a single Quest 1,
> firmware `49845030443200410` (v50, the final build). It is a record of what
> worked and what broke — not a vendor blessing. Read [Risk](#risk) before you
> start, and note that a few steps are explicitly marked *unverified* rather
> than quietly described as working.

---

## Contents

| | |
| --- | --- |
| **[1. Prerequisites](docs/01-prerequisites.md)** | Hardware, tools, firmware, drivers, and the checks to run *before* touching anything |
| **[2. Unlocking the bootloader](docs/02-unlock.md)** | CVE-2021-1931 via QuestStack or the WebUSB unlocker |
| **[3a. 90 Hz — kernel image + Magisk module](docs/03-90hz-magisk.md)** | `fastboot boot` a retimed image, flash it, patch userspace. The path used here |
| **[3b. 90 Hz — OrangeFox + system partition](docs/04-90hz-system-partition.md)** | The public alternative: recovery, real `/system` patch, FBE disabled |
| **[4. Accountless setup](docs/05-accountless.md)** | Skipping activation, and making SystemUX work with no OCMS |
| **[5. Guardian](docs/06-guardian.md)** | Why the boundary never appears after an accountless setup, and the one flag that fixes it |
| **[6. SteamVR chaperone fallback](docs/07-chaperone-fallback.md)** | PC-side bounds, if Guardian cannot be restored |
| **[7. Launchers and quality-of-life](docs/08-qol.md)** | Streaming setup, autostart, LSPosed, and the launchers that failed |
| **[8. Verification](docs/09-verification.md)** | Proving it is real 90 Hz, not a property |
| **[9. Troubleshooting](docs/10-troubleshooting.md)** | The failures actually hit, and what they mean |
| **[10. Reverting](docs/11-revert.md)** | A/B slot toggle, module removal, kernel restore, full stock |
| **[11. Reference configuration](docs/12-reference.md)** | The as-built state, hashes, and the ten smali patches |
| **[12. Sources](docs/13-sources.md)** | Every upstream project this depends on |

Helper scripts are in [`scripts/`](scripts/); the sanitized accountless module
builder is in [`accountless/`](accountless/).

## Why 90 Hz is not just a property

`debug.oculus.refreshRate=90` is easy to set. It changes nothing on its own,
because the Quest 1's display pipeline refuses 90 at four separate layers:

1. **Panel timings** — the device tree in `boot.img` only carries entries for 60
   and 72 Hz. Without a retimed DTB the panel physically runs at 72.
2. **Composer HAL** — the rate list is compiled in as a `{72,60}` pair.
3. **`VrDriver.apk`** — `libvrapiimpl` validates requested rates against its own
   vector and silently drops anything it does not know.
4. **`libxrspdhelper.so`** — xrspd discards rates with no matching timing entry.
   Feed it `{120,90}` with no arm to handle them and you get a **black screen**,
   not an error.

On top of that, the panel's pixel clock and the `dynamic_bitclk` the composer
programs do not always agree after boot, which shows up as a sliced or torn
image until you sleep and wake the headset. A correct setup either fixes the
clock at boot or tells you it could not.

That is why this is a patching job and not a `setprop` job — and why
[verification](docs/09-verification.md) compares two clock registers instead of
trusting a property.

## The two 90 Hz paths

They are not equivalent. Pick deliberately.

| | **3a — kernel + Magisk module** | **3b — OrangeFox + `/system` patch** |
| --- | --- | --- |
| What is modified | `boot` (DTB only), userspace libs overlaid by Magisk | `boot` + the real `system` partition |
| `/system` written | No | Yes |
| dm-verity | Enforcing | Enforcing |
| File-based encryption | Untouched, `/data` stays encrypted | **Disabled**, requires a factory reset |
| Reversible | Flash stock `boot` + remove module | Restore backup; `/data` still gone |
| Auditability | Community binary, no source | Public kernel and device tree |
| Extra | — | OrangeFox recovery, hardware-button nav |

Most auditable: **3b**. Keeps encryption and `/system` clean: **3a**, at the cost
of trusting a community-built `boot.img`.

## The Guardian surprise

The step almost nobody anticipates: disabling first-time setup also skips
Guardian (boundary) setup, and the headset then has **no play space at all**.
It is not a broken setting — it is one preference the bypassed OOBE would have
set, plus one intent the shell already knows how to handle.

```sh
adb shell su -c "oculuspreferences --setc first_time_nux_allow_guardian true"
adb shell su -c "am broadcast -a com.oculus.vrshell.intent.action.GUARDIAN -p com.oculus.vrshell --es intent_data systemux://guardian/roomscale-setup --es uri '' --es intent_pkg com.valvesoftware.steamlinkvr --ei guardian_action_type 0 --es intent_cmd ''"
```

Wear the headset before running the second one. Full detail, root cause and the
debug channel in [5. Guardian](docs/06-guardian.md).

## Risk

- **Unlocking wipes the headset and is irreversible in practice.** No supported
  re-lock, and no un-brick path for a Quest 1 whose bootloader chain is damaged.
- **A/B slots are the only real safety net.** Write to the inactive slot first,
  test it, and only then touch the one you boot from.
- **90 Hz is outside the panel's specification.** Heat, battery life and
  long-term wear are yours. 38 °C was normal under load in testing.
- **You lose Meta account services** once accountless: store, cloud saves,
  casting, account-bound licences. Sideloading becomes the only install path.
- **Panel variants differ.** The 90 Hz timings are carried on the Samsung
  (`lightman`) panel node; the AUO node is left at 72. `fastboot boot` tells you
  which you have before you commit.
- **Nothing ties tracking to the room.** Even with a boundary, recentring from a
  different spot each session moves it. Recentre from the same physical place.

Assume you can lose the headset. If that is not acceptable, stop here.

## What "sanitized" means here

This repository was assembled from a real session on one headset. Before
publication: all binaries were dropped (boot images, module zips, APKs, OTAs —
every one is either Meta's copyrighted software or an unsigned community build),
and all device-identifying data was stripped (serial, MAC, SSID, LAN IPs, PC host
name, absolute user paths, downloaded-file locations).

What was kept is what makes the guide checkable: build numbers, file hashes,
measured clock rates and frame timings, package names, and upstream attribution.

The full removal inventory is in [SANITIZATION.md](SANITIZATION.md), including the
two open problems that were documented rather than tidied away.

## License

Text and scripts: [MIT](LICENSE). That does not extend to any upstream binary,
image, or Meta software referenced here — see [NOTICE.md](NOTICE.md).
