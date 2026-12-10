# 12. Reference configuration

An as-built record of a working headset, so you can compare yours against a known
good state. Everything here was read off the device or parsed from the images —
none of it is copied from someone else's guide.

Values that identify a specific unit (serial, MAC address, network name, IP,
PC host name) are deliberately absent. See [SANITIZATION.md](../SANITIZATION.md).

## Device

| | |
| --- | --- |
| Model | Quest 1 (`monterey`), 64 GB |
| Build | `49845030443200410` (v50, final) |
| Fingerprint | `oculus/vr_monterey/monterey:10/QQ3A.200805.001/49845030443200410:user/release-keys` |
| Active slot | `b` — slot `a` holds stock boot |
| Bootloader | unlocked — `flash.locked=0`, `verifiedbootstate=orange` |
| Panel type | `ro.boot.panel_type=1TJ350` (varies by unit — see note below) |
| Root | Magisk 30.7, `su` granted to shell permanently |
| Encryption | FBE **on** (`fileencryption=ice`) — never disabled |
| Verity | **on** (`KEEPVERITY=true`, cmdline `buildvariant=user`) |
| Account | **none** — activation bypassed, `firsttimenux` disabled |

> `ro.boot.panel_type` is the single most important thing to check before buying
> into the 90 Hz claim: the DTB retimes the Samsung (`sdc_lightman`) node and
> leaves the AUO node at 72. A 90 Hz image on an AUO unit silently does nothing.

## 90 Hz — proven state

```
debug.oculus.refreshRate     90
display mode                 90.0 only (60/72 gone)
panel pclk                   133,005,600 Hz
dynamic_bitclk               798,033,600 Hz  /6 = 133,005,600  (exact match)
module log                   "panel clock resynced for 90"
```

Live PCVR stream, steady state over one minute:

```
FPS 59x90/90, 1x91/90, none lower
Tear=0, Stale=0 (9/10 samples; 1 on the other)
TW=5.32  App=5.29  CPU&GPU=6.47 ms of an 11.1 ms budget
Temp=38.0 C
```

**`Stale` is the real metric.** `FPS=90/90` alone only proves the compositor
presents at panel rate; stale frames mean reprojection.

## Installed on the headset

| Item | Detail |
| --- | --- |
| `vd90hz` Magisk module | Juspertinry "Quest 1 90Hz override" **v4.2** — composer HAL, `VrDriver.apk`, `libxrspdhelper.so`, `device_props.json`, props, panel-clock resync at boot |
| `systemux_dock` Magisk module | **v7, built locally** — patched `SystemUX.apk`: accountless OCMS shim + customizable dock. See below |
| `steamlink_autostart` Magisk module | local v1.0 — starts Steam Link ~12 s after boot. **This is the daily driver** |
| `com.valvesoftware.steamlinkvr` | Steam Link VR 2.0.24, patched for Quest 1 (`SteamLinkQ1`) |
| `alvr.client.stable` | ALVR client 20.14.1 — installed, streamer downloaded, **never tested** |
| `com.topjohnwu.magisk` | 30.7 |
| Zygisk | enabled (`magisk --sqlite`: `zygisk=1`) |
| `zygisk_lsposed` | LSPosed v1.9.2 (7024) + manager `org.lsposed.manager`. **No modules active** |
| Removed | `com.threethan.launcher` (never rendered); `org.codeberg.anonymous950.questenhancer` (superseded); `aaa.QuestAppLauncher.App` (hung on load) |

## Artifacts and hashes

Recorded so you can confirm you are working with the same files. **Verify your
own copies** — a hash here is evidence about *these* files, not a guarantee about
what a mirror serves you today.

| File | What it is | Hash |
| --- | --- | --- |
| `boot_a_stock.img` | stock v50 boot, 64 MiB — **the undo** | SHA-256 `141856BFEAF36E73D56A33E500DEE1A2B0EB93D6B950B9C9D60A9F647386497E` |
| `q1_v50.zip` | full OTA, 834 MB — **full restore** | SHA-256 `7C1F75ECD807B59D5215A67FF69E8E8C6DA4B966EB08464D48E00D2D5A8B6AAA` |
| `q1_90hz-boot.img` | retimed kernel image | SHA-256 `1541A4DB5CAC7C29902491F74692CBF98D2ED17BBB02FCA2EAFB9F3B0D079800` |
| `q1_90hz-v4.2.zip` | `vd90hz` Magisk module | MD5 `546f5acede29beed86b6b82a00c68b8c` |
| `QuestStack-windows-x64.zip` | unlock tool | SHA-256 `6B77FD835EEE9EEBBD81943A6DF653172ACEF5F668E8662299C1007367BF8736` |
| `alvr_client_android.apk` | ALVR 20.14.1 client | SHA-256 `BE68FEEB02665E3D69F1CDBCABF38EA4D15C42868A7EC6B5E698DBEFEE4E4E36` |

`boot_a_stock.img` is the whole undo for the kernel:
`fastboot flash boot_b boot_a_stock.img`.

## What is inside the 90 Hz boot image

Read by parsing it, not assumed:

- 64 MiB raw **partition dump** (35 MiB of trailing zeros), boot header v0, page
  size 4096.
- Kernel: `Linux version 4.4.205-perf+ (twsvcscm@…fbinfra.net)` — **Meta's stock
  kernel**, gzip.
- Appended QCDT with 14 `vs1` DTBs. The Samsung (`sdc_lightman`) node carries
  90 Hz; the AUO node stays at 72.
- cmdline stock: `buildvariant=user`, `veritykeyid=…` → verity intact.
- Ramdisk Magisk-patched; `.backup/.magisk` = `KEEPVERITY=true`,
  `KEEPFORCEENCRYPT=true`.
- **No system-partition edits in this stack.** The SystemUX patch is a Magisk
  overlay, not a partition write.

## `systemux_dock` — the ten smali patches

Upstream: [`LucentW/systemux-accountless`](https://github.com/LucentW/systemux-accountless)
(no releases; build from source). Targets SystemUX **`50.0.0.198.257`** — exactly
the v50 build.

Each anchor is asserted to occur exactly once, so a different SystemUX build
fails loudly at patch time instead of producing a subtly broken APK.

| Patch | Effect |
| --- | --- |
| `DeviceConfigHelper.getBoolean` | force `AUI_BAR_CUSTOMIZATION`, `…_DRAG`, `AUI_SHOW_UNKNOWN_SOURCES_IN_DYNAMIC_APP_BAR` true |
| `DynamicAppsViewModel` | pinned cap 5 → 10, unknown sources always allowed, default/permanent pin lists emptied, Meta tiles stripped |
| `…initializeAppStateBroadcaster$1`, `…Observer$1` | cap constants |
| `OVRLibrary.getAllApps()` / `getApp()` | renamed to `*Ocms`, replaced with shims serving locally installed non-system apps (via `UnknownSourcesUtil` + `DynamicAppsUtil`) |
| `LibraryApiUtil` | duplicate `getApplications_BLOCKING` as `getOcmsApplications_BLOCKING` |
| `LibraryAppUtils.addPinOptionToMenu` | private → public |
| `LibraryContentAdapter` | Pin/Unpin for unknown sources, `PackageManager` icons for local apps |
| `LibraryViewModel$3` | keep the "Unknown Sources" section empty (avoid duplicates) |
| `UnknownSourcesUtil$Companion` | point at the raw OCMS list |

The repack keeps the original **v1 signature**: only the dex entries change, and
the `AndroidManifest.xml` digest that Android 10 checks is untouched.

Rollback: `adb shell su -c "touch /data/adb/modules/systemux_dock/disable"`, then
reboot.

## Known limitations / open items

- **No Meta account** → no store, cloud saves, casting. Sideload-only. The OCMS
  shim makes local apps *look* like a library, which is as close as it gets.
- **Wired streaming not enabled.** Steam Link calls `svc usb setFunctions ncm`;
  stock Quest 1 rejects it. Needs `q1_steamlink_usb.zip` from the patcher repo.
  Wireless works.
- **Wi-Fi ADB persists** (`persist.adb.tcp.port=5555`). Convenient, and a
  standing remote debug port whenever Wi-Fi is up. Undo by clearing the property.
- **The IP is DHCP** and moves between sessions; a DHCP reservation stops
  shortcuts breaking silently.
- **SteamVR updates replace the APK** → re-run `quest1_patcher.py`, reinstall.
- **Launcher attempts all failed** — autostart is the practical answer.
- **ALVR untested.** The official client is *not* the 90 Hz-patched build.
- **Panel variant risk:** 90 confirmed on the Samsung node; an AUO-panel Quest 1
  stays at 72.
- **Guardian reboot survival untested**, as is per-room memory and the
  `stationary-setup` link.
- **A `shellenv` / Guardian `SYSTEM_SETUP_ACTIVE` loop was hit once** and its fix
  was never captured. If you find it, it belongs in
  [Troubleshooting](10-troubleshooting.md).

## Continue

- [13. Sources](13-sources.md)
