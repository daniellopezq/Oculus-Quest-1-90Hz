# 12. Sources

Every project this depends on, with what each one actually gives you. Nothing
here is vendored into this repository — see [NOTICE.md](../NOTICE.md).

## The 90 Hz stack

**Juspertinry** — the 90 Hz `boot.img` and the `vd90hz` Magisk module.
*Distributed through the Quest modding community; no public source repository.*
This is the path documented in [3a](03-90hz-magisk.md). Its provenance is the
weakest link in the whole setup — weigh that before choosing it.

[**TheCez/quest1-90hz-orangefox**](https://github.com/TheCez/quest1-90hz-orangefox)
— the public alternative in [3b](04-90hz-system-partition.md): an OrangeFox
recovery that boots alongside stock, plus a true-90 Hz system-partition patch.
Public releases with source:

- [`quest1-monterey-kernel`](https://github.com/TheCez/quest1-monterey-kernel) —
  kernel patches: dual-boot handoff, true 90 Hz panel timing
- [`quest1-monterey-devicetree`](https://github.com/TheCez/quest1-monterey-devicetree)
  — OrangeFox device tree: VR stereo fix, hardware-button nav, decrypt fix, boot
  handoff

[**n0tmast3r/alvr-quest1-90hz-builder**](https://github.com/n0tmast3r/alvr-quest1-90hz-builder)
— ALVR client patched for 90 Hz on Quest 1. Actions artifact only.

## Unlocking

[**darknight1050/quest1-bootloader-unlocker-web**](https://github.com/darknight1050/quest1-bootloader-unlocker-web)
— the WebUSB unlocker at <https://quest1-unlock.skystate.ch/>. Rolls the inactive
slot's boot chain back to a vulnerable `abl`, unlocks through CVE-2021-1931, then
restores. MIT, and the most inspectable implementation.

[**darknight1050/quest-bootloader-unlocker**](https://github.com/darknight1050/quest-bootloader-unlocker)
— the original reference implementation the WebUSB tool reimplements.

[**starseed12345/QuestStack**](https://github.com/starseed12345/QuestStack) —
packaged Windows unlock flow: verifies the build, roots, backs up, downgrades,
unlocks, restores, wipes. Easier to click through; less to inspect.

**ionstack** — the kernel exploit both tools root the headset with, by
[Beomjun](https://github.com/liemeldert) and
[darknight1050](https://github.com/darknight1050). Every privileged step — reading
partitions, the backup, the downgrade — runs on top of it.

[**darknight1050/quest_kernel_build**](https://github.com/darknight1050/quest_kernel_build)
— reproducible Quest 1 kernel builds, and the clearest explanation of why an
unsigned kernel cannot verify `/system`.

## The accountless shell

[**LucentW/systemux-accountless**](https://github.com/LucentW/systemux-accountless)
— Magisk module that patches `SystemUX.apk` for use without a Meta account:
customizable dock and an OCMS shim. No releases; build from source. The
[`accountless/`](../accountless/) directory in this repository is a sanitized
fork of its builder.

[**Anonymous941/QuestEnhancer**](https://github.com/Anonymous941/QuestEnhancer)
— Xposed quality-of-life module for v50. Superseded by the SystemUX patch here,
but useful, and the reason LSPosed is worth installing.

## Streaming

[**MisterAnderson91/quest1-steamlink-patcher**](https://misteranderson91.github.io/quest1-steamlink-patcher/)
— makes Valve's Steam Link VR client run on the Quest 1. MIT; CLI patcher in the
repo. Also ships the `q1_steamlink_usb` module for wired NCM streaming.

[**ALVR**](https://github.com/alvr-org/ALVR) — open-source alternative streaming
stack. Client installed here but never tested.

[**OpenVR-Advanced-Settings**](https://github.com/OpenVR-Advanced-Settings/OpenVR-AdvancedSettings)
— used as an *untested* fallback for PC-side chaperone bounds in
[7](07-chaperone-fallback.md). GPL-3.0, Steam app `1009850`.

## Firmware and documentation

**Community firmware archive** — `cocaine.trade/Quest_firmware`, full OTA builds
for the Quest family. Verify checksums; it is a third-party mirror.

**Meta — Android system properties**
(`developers.meta.com/horizon/llmstxt/documentation/native/android/ts-systemproperties.md`)
— the official statement that the Quest 1 is 60/72 Hz. Useful when someone claims
90 Hz was always supported.

**Meta — Quest 1 Pairing Failure investigation**
(<https://developers.meta.com/vr/support/investigations/1197537128987080/>) — the
open issue behind "the phone app will not pair".

## What is deliberately not linked

- Direct download links to the community `boot.img` and `vd90hz` zip. Get them
  from the community, not from a guide mirror — a stale mirror of a boot image is
  how slots die.
- Any patched APK or Magisk zip built from these instructions. Build your own
  from your own device's files.

## Continue

- [11. Reference configuration](12-reference.md)
- [Back to the top](../README.md)
