# systemux_dock — accountless SystemUX patch

A sanitized fork of
[`LucentW/systemux-accountless`](https://github.com/LucentW/systemux-accountless).
It patches `SystemUX.apk` on a Quest 1 running the final firmware so the shell is
usable **without a Meta account**.

See [the accountless chapter](../docs/05-accountless.md) for where this fits in
the overall process.

## What it changes

**Dock**

- Enables the hidden bar-customization flags, so the dock is actually editable.
- Lets any app be pinned from the Library menu — sideloaded apps included.
- Raises the pinned-app cap from **5 to 10**.
- Stops forcing Explore, Store, Messenger/People and Share onto the bar, and
  drops them out of an already-saved pinned list.

**OCMS shim**

Without an account, OCMS reports no apps, so `OVRLibrary.getAllApps()` and
`getApp()` return nothing and the Library, app permissions, App Lock,
notifications and storage pages are all empty. The patch renames the original
methods to `*Ocms` and substitutes shims that fall back to the locally installed
(non-system) apps.

- Library tiles for local apps use the package icon from `PackageManager`.
- The separate "Unknown Sources" section is kept **empty** on purpose — those
  apps now appear in the normal Library instead of twice.

**Not included:** more than three multitasking windows. That layout is
hard-coded in VrShell's native `libshell.so` and cannot be changed from smali.

## Requirements

- The stock APK, pulled from **your own** headset. It is not in this repository
  and cannot be — it is Meta's software. See [NOTICE.md](../NOTICE.md).
- Target is SystemUX **`50.0.0.198.257`**, i.e. firmware `49845030443200410`.
- `python3` (3.8+)
- `baksmali` and `smali` 3.x on `PATH`, plus a JDK. The `-fat.jar` distributions
  ship a usable wrapper.

Every patch asserts its anchor occurs **exactly once**. On a different SystemUX
build the build fails at the first mismatched anchor — you get a loud error, not
a subtly broken APK that bricks your shell.

## Build

```sh
adb shell su -c "cp /system/priv-app/SystemUX/SystemUX.apk /sdcard/SystemUX.apk"
adb pull /sdcard/SystemUX.apk SystemUX.apk

python3 build.py SystemUX.apk
```

Output:

```
build/SystemUX.apk                 the patched APK
build/systemux_dock-v7.zip         the Magisk module
```

The build prints the input's SHA-256 first. Record it — if you rebuild later and
the number changed, you are not patching the same APK.

Options:

```
--author NAME       author shown in the Magisk app
--module-id ID      module id (default: systemux_dock)
--version N         module versionCode (default: 7)
```

## Install

Preferred: **Magisk app → Modules → Install from storage → `systemux_dock-v7.zip`**.
This runs with the app's already-granted root and sidesteps the invisible
superuser prompt.

Or from a shell:

```sh
adb push build/systemux_dock-v7.zip /sdcard/
adb shell su -c "magisk --install-module /sdcard/systemux_dock-v7.zip"
adb reboot
```

## Verify

After the reboot, with at least one app sideloaded:

- The Library lists your sideloaded apps, with their real icons.
- The dock can be edited, and pinning an app from the Library works.
- An app's permissions page and App Lock list populate instead of hanging.
- The "Unknown Sources" section is empty, not duplicated.

## Undo

```sh
adb shell su -c "touch /data/adb/modules/systemux_dock/disable"
adb reboot
```

Or delete `/data/adb/modules/systemux_dock` entirely.

**ADB keeps working even if the shell UI breaks.** That is what makes this safe
to experiment with — a bad patch cannot lock you out of the headset, because
`adbd` does not depend on the shell.

## Why patching a system APK is safe here

The repack keeps the original **v1 signature** and replaces the file at its
existing path (`/system/priv-app/SystemUX/SystemUX.apk`) rather than installing a
second package alongside it. On Android 10, system-partition APKs only have their
`AndroidManifest.xml` digest checked, and that entry is byte-identical in the
output — only the dex entries change. `repack()` preserves compression type and
the `zipalign -p` page alignment that the APK needs to load efficiently.

## How this fork differs from upstream

Sanitization only — **no patch logic was changed**. The ten smali patches, their
anchors, the repack routine and the module layout are upstream's work.

Changed:

- `sys.argv` handling replaced with `argparse` (`--author`, `--module-id`,
  `--version`, explicit output directory).
- The hardcoded module author removed from `MODULE_PROP`; it is now a parameter
  with a neutral default, so attribution lives in this README instead of in a
  personal handle baked into the zip.
- Added up-front validation: input exists, both dex files are present, and
  `baksmali`/`smali` are on `PATH` before any work starts.
- Added input SHA-256 output for reproducibility.
- Clearer failure messages.

Upstream has no `LICENSE` file. This fork adds no restriction of its own beyond
the MIT grant on the added code (see [LICENSE](../LICENSE)); the patch logic
remains the upstream author's, credited in [NOTICE.md](../NOTICE.md).

## Legal

You are modifying software on a device you own, for your own use. Redistributing
the patched APK almost certainly violates Meta's copyright — it is derived from
`SystemUX.apk`. Keep it on your own headset. Nothing here is legal advice.
