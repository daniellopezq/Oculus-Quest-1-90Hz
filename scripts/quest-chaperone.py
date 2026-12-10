"""quest-chaperone.py - write a rectangular SteamVR chaperone from the PC.

Fallback for an accountless Quest 1 with no Meta Guardian. Steam Link's vrlink
driver sends a default 1.2 x 1.2 m box; this replaces the *bounds only* with a
W x D rectangle centred on the current standing origin (wherever you last
recentred). Standing/seated poses are left untouched.

This draws walls inside SteamVR only. Nothing appears in Quest home or menus, and
there is NO warning when you cross it. Use it because you have no Guardian, not
because you prefer it. See docs/07-chaperone-fallback.md.

Needs SteamVR running - start it from the headset via Steam Link first.
Uses the openvr_api.dll that ships with SteamVR; nothing to install.

  python quest-chaperone.py status
  python quest-chaperone.py set 2.5 2.5
  python quest-chaperone.py watch 2.5 2.5    # re-applies after every recentre / reconnect

  python quest-chaperone.py --dll "D:\\Steam\\...\\openvr_api.dll" status
"""
import ctypes as C
import glob
import json
import os
import sys
import time

WALL_HEIGHT = 2.43
APP_BACKGROUND = 3          # EVRApplicationType: fails cleanly if SteamVR is not running
CONFIG_LIVE = 1             # EChaperoneConfigFile_Live
IMPORT_BOUNDS_ONLY = 0x0001  # EChaperoneImport_BoundsOnly

# VR_IVRChaperoneSetup_FnTable slots (openvr_capi.h order)
COMMIT, REVERT, EXPORT_LIVE, IMPORT_TO_WORKING = 0, 1, 15, 16

REL = os.path.join("steamapps", "common", "SteamVR", "bin", "win64", "openvr_api.dll")


def find_dll():
    """Locate SteamVR's openvr_api.dll without hardcoding one machine's layout."""
    env = os.environ.get("STEAMVR_DLL")
    if env:
        if os.path.isfile(env):
            return env
        sys.exit(f"STEAMVR_DLL is set but does not exist: {env}")

    candidates = [
        r"C:\Program Files (x86)\Steam",
        r"C:\Program Files\Steam",
    ]

    # Ask the registry where Steam is, in case it is on another drive.
    try:
        import winreg
        for root, key in ((winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam"),
                          (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Valve\Steam")):
            try:
                with winreg.OpenKey(root, key) as k:
                    for value in ("SteamPath", "InstallPath"):
                        try:
                            candidates.append(winreg.QueryValueEx(k, value)[0])
                        except OSError:
                            pass
            except OSError:
                pass
    except ImportError:
        pass

    for base in candidates:
        p = os.path.join(base, REL)
        if os.path.isfile(p):
            return p

    # Last resort: a couple of well-known depths under Program Files.
    for pattern in (r"C:\Program Files*\Steam\steamapps\common\SteamVR",):
        for hit in glob.glob(pattern):
            p = os.path.join(hit, "bin", "win64", "openvr_api.dll")
            if os.path.isfile(p):
                return p

    sys.exit(
        "Could not find openvr_api.dll.\n"
        "Set STEAMVR_DLL to its full path, or pass --dll <path>.\n"
        "It normally lives in ...\\steamapps\\common\\SteamVR\\bin\\win64\\"
    )


class Setup:
    def __init__(self, dll=None):
        self.dll = dll or find_dll()
        self.api = C.CDLL(self.dll)
        self.api.VR_InitInternal.restype = C.c_void_p
        self.api.VR_InitInternal.argtypes = [C.POINTER(C.c_int), C.c_int]
        self.api.VR_GetGenericInterface.restype = C.c_void_p
        self.api.VR_GetGenericInterface.argtypes = [C.c_char_p, C.POINTER(C.c_int)]
        err = C.c_int(0)
        self.api.VR_InitInternal(C.byref(err), APP_BACKGROUND)
        if err.value:
            sys.exit(f"SteamVR not reachable (init error {err.value}). "
                     "Connect Steam Link from the headset first.")
        tbl = self.api.VR_GetGenericInterface(b"FnTable:IVRChaperoneSetup_006", C.byref(err))
        if err.value or not tbl:
            sys.exit(f"IVRChaperoneSetup_006 not available (error {err.value})")
        self.tbl = C.cast(tbl, C.POINTER(C.c_void_p))

    def fn(self, slot, restype, *argtypes):
        return C.CFUNCTYPE(restype, *argtypes)(self.tbl[slot])

    def close(self):
        self.api.VR_ShutdownInternal()

    def export_live(self):
        f = self.fn(EXPORT_LIVE, C.c_bool, C.c_char_p, C.POINTER(C.c_uint32))
        n = C.c_uint32(0)
        f(None, C.byref(n))
        if n.value == 0:
            return None
        buf = C.create_string_buffer(n.value + 16)
        n = C.c_uint32(len(buf))
        if not f(buf, C.byref(n)):
            return None
        data = json.loads(buf.value.decode("utf-8"))
        if data.get("jsonid") != "chaperone_info":   # proves the slot index is right
            sys.exit("Unexpected data from ExportLiveToBuffer; refusing to write.")
        return data

    def apply_rect(self, w, d):
        data = self.export_live()
        if not data or not data.get("universes"):
            return False
        x, z, h = w / 2.0, d / 2.0, WALL_HEIGHT
        corners = [(-x, -z), (x, -z), (x, z), (-x, z)]
        quads = []
        for i in range(4):
            (ax, az), (bx, bz) = corners[i], corners[(i + 1) % 4]
            quads.append([[ax, 0, az], [ax, h, az], [bx, h, bz], [bx, 0, bz]])
        for u in data["universes"]:
            u["collision_bounds"] = quads
            u["play_area"] = [w, d]
        payload = json.dumps(data).encode("utf-8")
        self.fn(REVERT, None)()
        ok = self.fn(IMPORT_TO_WORKING, C.c_bool, C.c_char_p, C.c_uint32)(payload, IMPORT_BOUNDS_ONLY)
        if not ok:
            return False
        return bool(self.fn(COMMIT, C.c_bool, C.c_int)(CONFIG_LIVE))


def summary(data):
    if not data or not data.get("universes"):
        return "no chaperone universe"
    u = data["universes"][0]
    pa = u.get("play_area", [0, 0])
    xs = [c[0] for q in u.get("collision_bounds", []) for c in q]
    zs = [c[2] for q in u.get("collision_bounds", []) for c in q]
    ext = f"x {min(xs):+.2f}..{max(xs):+.2f}  z {min(zs):+.2f}..{max(zs):+.2f}" if xs else "no walls"
    return (f"universe {u.get('universeID')}  play_area {pa[0]:.2f} x {pa[1]:.2f} m  "
            f"walls {len(u.get('collision_bounds', []))}  {ext}")


def matches(data, w, d):
    if not data or not data.get("universes"):
        return False
    pa = data["universes"][0].get("play_area", [0, 0])
    return abs(pa[0] - w) < 0.01 and abs(pa[1] - d) < 0.01


def main():
    a = sys.argv[1:]
    dll = None
    if a[:1] == ["--dll"]:
        if len(a) < 2:
            sys.exit(__doc__)
        dll = a[1]
        a = a[2:]
    cmd = a[0] if a else "status"
    s = Setup(dll)
    try:
        if cmd == "status":
            print(summary(s.export_live()))
        elif cmd in ("set", "watch"):
            if len(a) < 3:
                sys.exit(__doc__)
            w, d = float(a[1]), float(a[2])
            if not (0.5 <= w <= 10 and 0.5 <= d <= 10):
                sys.exit("width/depth must be 0.5-10 m")
            print("before:", summary(s.export_live()))
            print("applied:", s.apply_rect(w, d))
            print("after: ", summary(s.export_live()))
            if cmd == "watch":
                print("watching; Ctrl+C to stop", flush=True)
                # A long-lived client keeps a stale copy of the live bounds after a
                # recentre (ZeroPose update), so reconnect for every check.
                while True:
                    s.close()
                    time.sleep(2.0)
                    s = Setup(dll)
                    live = s.export_live()
                    if live and not matches(live, w, d):
                        ok = s.apply_rect(w, d)
                        print(time.strftime("%H:%M:%S"), "bounds reverted -> re-applied:", ok,
                              "|", summary(live), flush=True)
        else:
            sys.exit(__doc__)
    finally:
        s.close()


if __name__ == "__main__":
    main()
