# 7. SteamVR chaperone fallback

Use this **only if** [the real Guardian fix](06-guardian.md) cannot be applied —
for example a headset where you cannot get root, or one where the flag will not
stick.

It draws a rectangular boundary **inside SteamVR on the PC only**. Nothing
appears in the Quest home, the shell, or any non-SteamVR app. **It gives no
warning when you cross it.** Treat it as a visual reference, not a safety
system, and get the real Guardian working if you possibly can.

## Why the PC side is involved at all

You might expect to find a SteamVR room-setup file and edit it. There isn't one
in this configuration:

- **There is no `chaperone_info.vrchap`** under the Steam config directory when
  streaming via Steam Link. Verified on SteamVR 2.18.4 with the `vrlink` driver.
- Under Steam Link the chaperone is **not PC-side by default**: `vrserver.txt`
  shows `vrlink: UpdateChaperone got new universe (len ~930)` and
  `Configuring VRLINK Chaperone Prop container`, with a new universe ID every
  session. The driver supplies the universe **from the headset**.
- With no Guardian, the headset supplies a default **1.20 × 1.20 m** box, and
  SteamVR does not draw walls for it.
- SteamVR's own Room Setup under Steam Link only recentres and sets floor height
  (`NotifyRoomSetupStep` → `ResetZeroPose`). It never offers Room-Scale tracing.

So the options are: replace the bounds in the live chaperone, or stop importing
bounds from the driver and define them PC-side.

## Option A — `quest-chaperone.py` (bounds-only rewrite)

[`scripts/quest-chaperone.py`](../scripts/quest-chaperone.py) talks to SteamVR
through the `openvr_api.dll` that ships with it. Nothing to install.

It exports the **live** chaperone, replaces only the collision bounds and play
area with a `W × D` rectangle **centred on the current standing origin** —
wherever you last recentred — and commits it. Standing/seated poses are left
untouched.

**Start Steam Link from the headset first** so SteamVR is running, then on the PC:

```sh
python quest-chaperone.py status              # what is live right now
python quest-chaperone.py set 2.5 2.5         # one-shot: 2.5 x 2.5 m
python quest-chaperone.py watch 2.5 2.5       # re-apply after every recentre
```

`watch` exists because a long-lived OpenVR client keeps a **stale** copy of the
live bounds after a recentre (the ZeroPose update). The script therefore
disconnects and reconnects for every check rather than holding one session open.

`status` output looks like:

```
universe 0  play_area 2.50 x 2.50 m  walls 4  x -1.25..+1.25  z -1.25..+1.25
```

If it exits with *"SteamVR not reachable"*, SteamVR is not running — connect
from the headset first. The script deliberately initialises as an
`EVRApplicationType` background app (type 3) so it fails cleanly instead of
launching SteamVR.

The script locates `openvr_api.dll` automatically: `$STEAMVR_DLL` if set, then
the usual Steam library paths, then a `--dll` argument. Set `STEAMVR_DLL`
explicitly if you have Steam on a non-default drive.

## Option B — make SteamVR draw a floor outline

Even without bounds, SteamVR can draw a **ground perimeter** — a line on the
floor that is visible all the time, not only when you approach a wall. In
SteamVR's config, under `collisionBounds`:

```json
"collisionBounds" : {
   "CollisionBoundsCenterMarkerOn" : true,
   "CollisionBoundsColorGammaA" : 200,
   "CollisionBoundsFadeDistance" : 2.5,
   "CollisionBoundsGroundPerimeterOn" : true,
   "CollisionBoundsStyle" : 0
}
```

Defaults for comparison: alpha **153**, fade distance **0.7 m**, ground
perimeter and centre marker **off**. The ground perimeter is the one that
matters.

Close SteamVR before editing the file, and keep a backup. This only changes how
bounds are *drawn*; it does not create bounds. Pair it with Option A.

## Option C — OVR Advanced Settings (untested under `vrlink`)

If bounds cannot be injected, stop importing them from the driver and define
them PC-side:

1. Install **OVR Advanced Settings** (free, GPL-3.0 — Steam app `1009850`, or
   `OpenVR-Advanced-Settings/OpenVR-AdvancedSettings` on GitHub).
2. Enable its **"Force Use SteamVR Chaperone"** (experimental). It writes
   `collisionBounds.enableDriverBoundsImport = false`, i.e. stop importing
   bounds from the headset driver. Restart SteamVR.
3. Define the bounds, save them as a chaperone profile, enable **"Auto Apply
   Chaperone Profile"** and autostart it with SteamVR, so the shape is
   re-committed every session.

Not verified in this configuration. `github.com/OVRTools` was checked and has
nothing useful for this (a forward-arrow overlay, a C# wrapper, a battery
monitor).

## Verify the fallback

1. Clear the floor, stand in the middle, connect Steam Link, and sit in
   SteamVR Home or the void — **not** a game.
2. Look down: is there a floor outline and a centre marker? Reach a controller
   slowly toward the edge: does a grid wall appear?
3. On the PC during the session, in `steamapps\common\SteamVR\bin\win64`:
   `vrcmd.exe --universe` and `--chaperonesetuptest` to see whether bounds exist
   at all.

## Limits that apply whatever you do here

- **Chaperone exists only inside SteamVR.** Nothing in Quest home or menus.
- **The origin is not tied to the room.** With no Guardian, nothing anchors
  tracking to your physical space. The boundary is positioned relative to
  wherever the headset last recentred, so **it can land somewhere different each
  session and after every recentre.** Always recentre from the same physical
  spot — a mat in the middle of the room — and check the outline against the
  real room before moving.
- **Tracking loss** (dark room, covered cameras) removes the boundary's meaning
  along with the tracking.
- **No proximity warning.** Option A draws walls; it does not warn you. This is
  the fundamental difference from a real Guardian.

## Turn it off when the real Guardian works

`quest-chaperone.py watch` **overwrites the headset's bounds in SteamVR**, so
leaving it running defeats the purpose of fixing Guardian. Stop it, and disable
OVR Advanced Settings' proximity warnings in its ini, once the headset boundary
is live.

## Continue

- [9. Verification](09-verification.md)
- [10. Troubleshooting](10-troubleshooting.md)
