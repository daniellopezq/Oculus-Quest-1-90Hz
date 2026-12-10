# Notices and provenance

## What this repository contains

Original prose, original helper scripts, and one derived work: the Magisk module
builder under [`accountless/`](accountless/), which is a sanitized fork of
[`LucentW/systemux-accountless`](https://github.com/LucentW/systemux-accountless).

## What this repository does not contain, and cannot

**Meta / Oculus software.** `SystemUX.apk`, `VrDriver.apk`, the composer HAL,
`libxrspdhelper.so`, the kernel, and any OTA or firmware image are Meta
Platform Technologies' copyrighted software. None of it is redistributed here.
The accountless builder expects *you* to pull `SystemUX.apk` from *your own*
headset and patched copies never leave your device unless you choose to
distribute them — which you should assume is not licensed.

**Community prebuilt images.** The `boot.img` and `vd90hz` module referenced in
[3a](docs/03-90hz-magisk.md) are unsigned builds distributed through the Quest
modding community. They are not included. Their source repositories are not
publicly available, so this repository cannot vouch for their contents — see
the caveat in that document.

**The OrangeFox release assets** referenced in
[3b](docs/04-90hz-system-partition.md) belong to
[`TheCez/quest1-90hz-orangefox`](https://github.com/TheCez/quest1-90hz-orangefox)
and are distributed there. Download them from that project's releases, not from
mirrors.

## Attribution

None of this work would exist without the following. See
[docs/09-sources.md](docs/09-sources.md) for links and what each provides.

- **Juspertinry** — the 90 Hz boot image and the `vd90hz` Magisk module that
  this guide's primary path is built on.
- **`darknight1050`** — the Quest bootloader unlocker, `quest_kernel_build`, and
  the ionstack work; plus **Beomjun** for ionstack itself.
- **`starseed12345`** — QuestStack, the packaged unlock flow.
- **`TheCez`** — the OrangeFox recovery port and the public true-90 Hz system
  patch, plus the `monterey` kernel and device tree sources.
- **`LucentW`** — `systemux-accountless`, the accountless SystemUX patch that
  [`accountless/`](accountless/) is forked from.
- **`MisterAnderson91`** — the Steam Link Quest 1 patcher.
- **`Anonymous941`** — QuestEnhancer, referenced as a quality-of-life module.
- **`n0tmast3r`** — ALVR 90 Hz client patch.

## Legal position, stated plainly

Modifying a device you own is generally lawful where this was written, and
unlocking a bootloader is explicitly contemplated by some vendors' policies —
but not by Meta's. Expect that:

- The headset is far out of warranty, and none of this is supported.
- Circumventing the account requirement does not grant you a licence to any
  software you did not already own.
- Redistributing patched copies of Meta's APKs is almost certainly a
  copyright violation. Keep them on your own device.

If you are outside the jurisdiction this was written in, check your own local
law before proceeding. Nothing here is legal advice.

## License

MIT for this repository's text and scripts — see [LICENSE](LICENSE). Upstream
projects retain their own licenses; `systemux-accountless` carries none, so the
fork in [`accountless/`](accountless/) preserves its authors' attribution and
adds no restriction of its own beyond the MIT grant on the added code.
