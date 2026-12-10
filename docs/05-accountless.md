# 4. Accountless setup

After the unlock, the headset boots to the activation screen and demands a Meta
account. This section covers getting past that, and then making the shell
(SystemUX) actually usable once OCMS has no account to talk to.

Two separate problems, in this order:

1. **Activation** — the first-time setup panels block everything.
2. **An empty shell** — with no account, OCMS reports zero owned apps, so the
   Library, app permissions, App Lock, notifications, and storage pages are all
   blank or broken.

## Why the phone app will not help

Two things compound here, and neither is your fault:

- **A known pairing failure.** Meta has an open investigation literally titled
  *"Quest 1 Pairing Failure Across Multiple Setup Methods"*
  (`developers.meta.com/vr/support/investigations/1197537128987080/`). If you are
  stuck at "continue in the Meta app", that is the documented state, not a
  mistake in your setup.
- **A network dependency in the first-run check.** Do not misread an activation
  loop as an account problem. Logcat showed
  `DeviceAuthenticator: Unable to resolve graph.facebook-hardware.com` while the
  headset had no Wi-Fi and its clock was stuck at the build date. Getting the
  device online and letting NTP settle made it proceed. Check connectivity
  before assuming the account requirement is what is blocking you.

## Step 1 — Bypass activation

The first-time NUX is drawn by a panel service, `com.oculus.firsttimenux`.
Disabling that service is the step that actually matters; the two settings
below just mark setup as complete so nothing re-triggers it.

```sh
adb shell settings put secure user_setup_complete 1
adb shell settings put global device_provisioned 1
adb shell pm disable-user --user 0 com.oculus.firsttimenux
adb shell am force-stop com.oculus.firsttimenux
adb shell am force-stop com.oculus.vrshell
adb reboot
```

After the reboot you land in the shell instead of the activation flow.

**This is reversible**, and you should remember how before you need it:

```sh
adb shell pm enable com.oculus.firsttimenux
```

`scripts/` does not wrap this one, deliberately — it is four commands you should
read and understand rather than run blind.

> **Consequence worth knowing.** `firsttimenux` also runs the first-run
> Guardian (boundary) setup. Disabling it means that setup never happens, which
> is the entire reason [5. Guardian setup](06-guardian.md) exists. Do not skip
> that section — a headset with no floor calibration behaves oddly in every VR
> app afterwards.

## Step 2 — Patch SystemUX so the shell has something to show

With no account, `OCMS` (the Oculus content management service) knows about no
apps. `OVRLibrary.getAllApps()` and `getApp()` return nothing, so:

- the **Library** is empty even though you have sideloaded apps,
- **app permissions**, **App Lock**, **notifications** and **storage** pages do
  not populate,
- the dock only offers Store/Explore/Messenger/People/Share, none of which work.

The fix is a Magisk module that patches `SystemUX.apk` in place. The sanitized
builder lives in [`accountless/`](../accountless/) — see
[`accountless/README.md`](../accountless/README.md) for the full build and
install flow. In short:

```sh
# on the host, with the module's build deps installed (python3, baksmali, smali)
adb pull /system/priv-app/SystemUX/SystemUX.apk
python3 accountless/build.py SystemUX.apk
# -> build/SystemUX.apk and build/systemux_dock-v7.zip

adb push build/systemux_dock-v7.zip /sdcard/
# then: Magisk app -> Modules -> Install from storage
```

### What it changes

**Dock**

- Forces the hidden bar-customization flags on, so the dock is actually
  editable.
- Lets *any* app be pinned from the Library menu, sideloaded included.
- Raises the pinned-app cap from **5 to 10**.
- Stops forcing Explore, Store, Messenger/People and Share onto the bar, and
  drops them out of a saved pinned list.

**OCMS shim**

- `OVRLibrary.getAllApps()` / `getApp()` fall back to the locally installed
  (non-system) apps when OCMS returns nothing. Library, app permissions, App
  Lock, notifications and storage pages work again without an account.
- Library tiles for local apps use the package icon from `PackageManager`.
- The separate **"Unknown Sources"** section — with its warning — is kept
  empty, because those apps are now in the normal Library instead.

**Not included:** more than three multitasking windows. That layout is
hard-coded in VrShell's native `libshell.so` and cannot be changed from smali.

### Why patching a system APK is safe here

The patched APK keeps the original **v1 signature** and is shipped over the
existing one at `/system/priv-app/SystemUX/SystemUX.apk`. On Android 10,
system-partition APKs only have the `AndroidManifest.xml` digest checked, and
that entry is untouched by the patch. This is why the module replaces the file
rather than installing a second package alongside it.

### Undo

```sh
adb shell su -c "touch /data/adb/modules/systemux_dock/disable"
adb reboot
```

Or delete that directory. **ADB keeps working even if the shell UI breaks**, so
a bad patch is recoverable — you never lose your shell access. That is the
property that makes this safe to experiment with.

## Step 3 — What you no longer have

Be clear-eyed about the trade:

| Gone | Still works |
| --- | --- |
| Store / purchases | Sideloaded apps (`adb install`) |
| Cloud saves | Local saves per app |
| Casting | Steam Link / ALVR / Virtual Desktop streaming |
| Account-bound app licences | Apps you already own the APK for |
| App updates | Manual reinstall |

Anything you will want later must be installed **now**, while you still have an
account somewhere to get it from. Once accountless, `adb install` is the only
install path, and the APK is your responsibility.

## Continue

- [5. Guardian setup](06-guardian.md) — required, because you skipped first-run
- [6. Launchers and quality-of-life](07-qol.md)
- [7. Verification](08-verification.md)
