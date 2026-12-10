# Sanitization record

This repository was assembled from a working session on one physical Quest 1.
This file records exactly what was removed and why, so the result can be audited
and so anyone publishing a similar write-up knows what to look for.

## Removed

| Item | Was | Now |
| --- | --- | --- |
| Device serial number | A 14-character serial in the device table | Removed. Not needed to follow the guide — `adb devices` shows your own |
| Wi-Fi MAC address | Used for a DHCP reservation | Removed. The advice ("a reservation stops shortcuts breaking") is kept, the identifier is not |
| Home network SSID | Named in the network table | Removed |
| LAN IP addresses | Three observed DHCP leases | Removed. Referenced as `<headset-ip>` |
| PC host name | Appeared as Steam Link's `activeHostName` | Removed |
| Absolute user paths | `C:\Users\<name>\...` throughout the file map and rebuild instructions | Replaced with relative paths and generic tool locations |
| Desktop shortcut paths | Two `.bat` shortcuts on the original desktop | Removed |
| Browser-local paths | Download folder for the community boot image | Removed |
| Build-session attribution | A model-specific byline at the end of the Guardian notes | Removed. Provenance of the *work* is described in prose instead |
| Prebuilt binaries | Boot images, Magisk module zips, APKs, OTA zip, pulled system APKs | Not included. Links to upstream releases instead |
| Logs and dumps | `getprop`, partition tables, package inventories, `dumpsys`, screenshots | Not included |
| Local scratch tooling | One-off probe scripts, repackers, a read-only diagnostic sweep | Not ported (see below) |

## Kept deliberately

Not everything that looks like an identifier is sensitive. These were kept
because they are the same on every unit or are necessary to follow the guide:

- **Build numbers and fingerprints** (`49845030443200410`,
  `oculus/vr_monterey/...`) — identical across all headsets on that firmware.
  Without them the guide is unverifiable.
- **File hashes** of the artifacts — they identify *files*, not people, and they
  are the only way a reader can confirm they have the same binary.
- **Measured values** — panel clock rates, temperatures, frame timings, play-area
  dimensions, link speeds. These are the evidence the guide rests on.
- **Package and service names** — public Android identifiers.
- **Upstream author names and project URLs** — attribution, not personal data.
- **`ro.boot.panel_type`** — a panel part number shared by every unit with that
  panel. It is the single most important pre-flight check, so it stays.

## Known non-sensitive leftovers

Deliberate, and worth flagging so nobody mistakes them for a miss:

- The `ponytail-patch` comment prefix inside `accountless/build.py`. That is
  upstream's own marker, kept so the fork diffs cleanly against it.
- Example values like `2.5 2.5` in `quest-chaperone.py` — placeholders, not
  measurements.
- The `133005600` / `798033600` clock pair — a property of the panel timings, the
  same for every 90 Hz Quest 1.

## Not sanitized, because it should be fixed instead

Two things are recorded in the guide as **open problems** rather than tidied
away, because hiding them would mislead the next person:

1. **A `shellenv` / Guardian `SYSTEM_SETUP_ACTIVE` loop** was hit once during the
   session and the sequence that resolved it was never captured. It is documented
   as a known gap in
   [Troubleshooting](docs/10-troubleshooting.md#a-shellenv--guardian-system_setup_active-loop).
   If you hit it, record what you did.
2. **Three items are explicitly unverified** — Guardian reboot survival, per-room
   memory, and the `stationary-setup` link. They are marked as untested rather
   than described as working.

## If you fork this

Before publishing your own version, grep for:

```
serial   mac   SSID  192.168  10.0   username   Users\   C:\   .local
```

and for any `*.img`, `*.zip`, `*.apk` you may have dropped in the tree. The
[.gitignore](.gitignore) blocks the common binary extensions, but it cannot stop
a file you force-add.
