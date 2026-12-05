#!/usr/bin/env python3
# Sifu Custom Level - settings window for Linux (Steam / Proton, Heroic, ...). Same features and same file as customlevel.ps1
# (the Windows window). Run it OUTSIDE the game:   python3 customlevel_linux.py      (needs tkinter: sudo apt install python3-tk)
# Apply writes ../customlevel.lua (this file lives in Mods/InfiniteArena/tools/); the mod re-reads it every 2 s and uses it at the
# next Custom Level start / restart. The mod's answer (APPLIED / WAITING / ERROR) comes from ../customlevel_status.txt.
# Optional: --moddir <path to Mods/InfiniteArena> if this file was moved somewhere else.
# F6 in game (or selecting the Custom Level card) brings a running / minimised window to the front: the mod writes
# ../open_window.request and this window watches for it. Close (X / Alt+F4 / Quit) closes it normally. It closes by itself about
# 20 s after Sifu exits (the ../status.txt heartbeat stops). Starting it again also brings the open one back.
#   --minimized    start minimised; meant for the Steam launch option, so the window starts together with the game:
#                  python3 "<this file>" --minimized & WINEDLLOVERRIDES="dwmapi=n,b" %command%
#                  (gives up after 5 min if Sifu never starts)
#   python3 customlevel_linux.py --install-launcher    adds "Sifu Custom Level settings" to the desktop's app menu
#                                                     (remove: delete ~/.local/share/applications/sifu-customlevel.desktop)
import os
import re
import sys
import time

TYPES = ["Servant", "Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple", "SuperGrunt"]  # SuperGrunt = buffed "Last Man" Grunt
WEAPONS = ["Bottle", "WoodenStick", "WoodBat", "BoStaff", "MetalBat", "Knife", "Machete"]
WEAPON_TEXT = {"Bottle": "Bottle", "WoodenStick": "Wooden stick", "WoodBat": "Wooden bat", "BoStaff": "Bo staff",
               "MetalBat": "Metal bat", "Knife": "Knife (kodachi)", "Machete": "Machete"}
DEFAULTS = {"Infinite": True, "Count": 50, "MaxAtOnce": 8, "Weapons": True, "KeepBodies": False,
            "Mix": {"Servant": 40, "Grunt": 25, "Flashkick": 15, "BigGuy": 10, "Bodyguard": 10, "Firedisciple": 0, "SuperGrunt": 0},
            "WeaponMix": {"Bottle": 15, "WoodenStick": 15, "WoodBat": 15, "BoStaff": 15, "MetalBat": 15, "Knife": 15, "Machete": 10}}


def mod_dir():
    if "--moddir" in sys.argv:
        i = sys.argv.index("--moddir")
        if i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


MOD_DIR = mod_dir()
SETTINGS = os.path.join(MOD_DIR, "customlevel.lua")
STATUS = os.path.join(MOD_DIR, "customlevel_status.txt")
REQUEST = os.path.join(MOD_DIR, "open_window.request")   # written by the mod (F6 / card selected) = "show the window"
HEARTBEAT = os.path.join(MOD_DIR, "status.txt")          # the mod rewrites it every second while the game runs
GAME_RUNNING_AGE = 10    # heartbeat younger than this (s) = Sifu is running
AUTO_QUIT_AGE = 20       # Sifu was running and the heartbeat is older than this (s) = Sifu exited -> the window closes too
NO_GAME_TIMEOUT = 300    # with --minimized: no heartbeat at all within this (s) = Sifu didn't start -> give up


def heartbeat_age():
    try:
        return time.time() - os.path.getmtime(HEARTBEAT)
    except OSError:
        return None


def game_running():
    age = heartbeat_age()
    return age is not None and age < GAME_RUNNING_AGE
LOCK = os.path.join(MOD_DIR, "customlevel_linux.lock")
LAUNCHER = os.path.join(os.path.expanduser("~"), ".local", "share", "applications", "sifu-customlevel.desktop")


def install_launcher():
    me = os.path.abspath(__file__)
    os.makedirs(os.path.dirname(LAUNCHER), exist_ok=True)
    with open(LAUNCHER, "w", encoding="utf-8") as f:
        f.write("[Desktop Entry]\nType=Application\nName=Sifu Custom Level settings\n"
                "Comment=Settings window for the InfiniteArena Sifu mod\n"
                'Exec=python3 "%s"\nIcon=preferences-system\nTerminal=false\nCategories=Game;\n' % me)
    print("Added to the app menu: Sifu Custom Level settings  (" + LAUNCHER + ")")


def already_running():
    """True if another copy holds the lock. Then that copy is asked to show itself, and this one exits."""
    try:
        import fcntl
    except ImportError:          # not Linux: no single-instance check
        return False
    global _lock_file
    _lock_file = open(LOCK, "w")
    try:
        fcntl.flock(_lock_file, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return False
    except OSError:
        with open(REQUEST, "w") as f:
            f.write("show\n")
        return True


def clamp(v, lo, hi):
    return max(lo, min(hi, int(v)))


# ---------- read / write customlevel.lua (same simple patterns as the Windows window) ----------
def read_settings():
    s = {"Infinite": DEFAULTS["Infinite"], "Count": DEFAULTS["Count"], "MaxAtOnce": DEFAULTS["MaxAtOnce"],
         "Weapons": DEFAULTS["Weapons"], "KeepBodies": DEFAULTS["KeepBodies"],
         "Mix": dict(DEFAULTS["Mix"]), "WeaponMix": dict(DEFAULTS["WeaponMix"])}
    try:
        with open(SETTINGS, "r", encoding="utf-8") as f:
            txt = f.read()
    except OSError:
        return s

    def find(name, pat):
        m = re.search(r"(?m)^\s*" + name + r"\s*=\s*(" + pat + r")", txt)
        return m.group(1) if m else None

    for key in ("Infinite", "Weapons", "KeepBodies"):
        v = find(key, "true|false")
        if v is not None:
            s[key] = (v == "true")
    for key in ("Count", "MaxAtOnce"):
        v = find(key, r"\d+")
        if v is not None:
            s[key] = int(v)
    for t in TYPES:
        v = find(t, r"\d+")
        if v is not None:
            s["Mix"][t] = int(v)
    for w in WEAPONS:
        v = find(w, r"\d+")
        if v is not None:
            s["WeaponMix"][w] = int(v)
    return s


def settings_text(s):
    b = lambda v: "true" if v else "false"
    lines = [
        "-- Custom Level settings. Written by the settings window (F6 in game on Windows, tools/customlevel_linux.py on Linux);"
        " you can also edit it by hand.",
        "-- The mod re-reads this file every 2 s; changes are used at the next Custom Level start / restart.",
        "return {",
        "    Infinite  = %s," % b(s["Infinite"]),
        "    Count     = %d," % s["Count"],
        "    MaxAtOnce = %d," % s["MaxAtOnce"],
        "    Weapons   = %s,   -- only Servants and Grunts carry weapons" % b(s["Weapons"]),
        "    KeepBodies = %s,  -- dead enemies stay in the level" % b(s["KeepBodies"]),
        "    -- share of each enemy type (turned into percentages). 0 = type off.",
        "    Mix = {"]
    lines += ["        %-12s = %d," % (t, s["Mix"][t]) for t in TYPES]
    lines += ["    },", "    -- share of each weapon (turned into percentages). 0 = weapon off.", "    WeaponMix = {"]
    lines += ["        %-12s = %d," % (w, s["WeaponMix"][w]) for w in WEAPONS]
    lines += ["    },", "}"]
    return "\n".join(lines) + "\n"


def write_settings(s):
    tmp = SETTINGS + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(settings_text(s))
    os.replace(tmp, SETTINGS)   # the mod never sees a half-written file


# ---------- window ----------
def main():
    try:
        import tkinter as tk
    except ImportError:
        print("This window needs tkinter. Install it with:  sudo apt install python3-tk")
        print("(Or edit " + SETTINGS + " by hand: the mod re-reads it every 2 s.)")
        sys.exit(1)

    if not os.path.isdir(os.path.join(MOD_DIR, "Scripts")):
        print("Warning: " + MOD_DIR + " doesn't look like the mod folder (no Scripts/ inside).")
        print("Keep this file in Mods/InfiniteArena/tools/, or pass --moddir <path to Mods/InfiniteArena>.")

    if already_running():
        print("The settings window is already running: brought it to the front.")
        return
    try:
        os.remove(REQUEST)       # an old request from before this start: ignore it
    except OSError:
        pass

    root = tk.Tk()
    root.title("Sifu - Custom Level settings")
    root.resizable(False, False)
    try:
        root.attributes("-topmost", True)   # stay above the game (borderless / windowed mode)
    except tk.TclError:
        pass
    bold = ("TkDefaultFont", 10, "bold")
    loading = [False]

    inf = tk.BooleanVar()
    count = tk.IntVar()
    maxat = tk.IntVar()
    weap = tk.BooleanVar()
    keep = tk.BooleanVar()
    mix = {t: tk.IntVar() for t in TYPES}
    wmix = {w: tk.IntVar() for w in WEAPONS}
    pct, wpct, wscales = {}, {}, {}

    row = 0
    tk.Label(root, text="ENEMY COUNT", font=bold).grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    row += 1
    f = tk.Frame(root)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=16)
    tk.Checkbutton(f, text="Infinite", variable=inf).pack(side="left")
    tk.Label(f, text="  or exactly").pack(side="left")
    spin_count = tk.Spinbox(f, from_=1, to=999, width=5, textvariable=count)
    spin_count.pack(side="left", padx=4)
    tk.Label(f, text="enemies (then the arena ends)").pack(side="left")

    row += 1
    f = tk.Frame(root)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="FIGHTING AT ONCE", font=bold).pack(side="left")
    tk.Spinbox(f, from_=1, to=99, width=4, textvariable=maxat).pack(side="left", padx=6)
    tk.Label(f, text="enemies (at least 1)").pack(side="left")

    def add_bar(r, text, var, labels, name):
        tk.Label(root, text=text, width=14, anchor="w").grid(row=r, column=0, sticky="w", padx=(16, 0))
        sc = tk.Scale(root, from_=0, to=100, orient="horizontal", length=240, showvalue=False, variable=var, resolution=1)
        sc.grid(row=r, column=1)
        lab = tk.Label(root, text="0%", width=5, anchor="e")
        lab.grid(row=r, column=2, padx=(0, 12))
        labels[name] = lab
        return sc

    row += 1
    tk.Label(root, text="ENEMY MIX", font=bold).grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    for t in TYPES:
        row += 1
        add_bar(row, t, mix[t], pct, t)

    row += 1
    f = tk.Frame(root)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="WEAPONS", font=bold).pack(side="left")
    tk.Checkbutton(f, text="On (only Servants and Grunts carry weapons)", variable=weap).pack(side="left", padx=8)
    for w in WEAPONS:
        row += 1
        wscales[w] = add_bar(row, WEAPON_TEXT[w], wmix[w], wpct, w)

    row += 1
    f = tk.Frame(root)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="OTHER", font=bold).pack(side="left")
    tk.Checkbutton(f, text="Keep dead enemies (bodies stay in the level)", variable=keep).pack(side="left", padx=8)

    row += 1
    f = tk.Frame(root)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(12, 2))
    tk.Button(f, text="Apply", font=bold, width=8, command=lambda: apply()).pack(side="left")
    tk.Button(f, text="Defaults", width=8, command=lambda: (set_ui(DEFAULTS), dirty.config(text="unsaved changes - press Apply"))).pack(side="left", padx=8)
    tk.Button(f, text="Quit", width=6, command=lambda: close_app()).pack(side="right")
    dirty = tk.Label(f, text="", fg="dark orange")
    dirty.pack(side="left")
    row += 1
    tk.Label(root, text="Minimise this window (don't close it) to keep F6 in game working.\n"
                        "It closes by itself when Sifu exits.",
             fg="gray", justify="left").grid(row=row, column=0, columnspan=3, sticky="w", padx=16)

    row += 1
    status = tk.Label(root, text="", wraplength=420, justify="left", anchor="w")
    status.grid(row=row, column=0, columnspan=3, sticky="w", padx=16, pady=(6, 12))
    local_error = [False]

    def safe_int(var, lo, hi, fallback):
        try:
            return clamp(var.get(), lo, hi)
        except (tk.TclError, ValueError):
            return fallback

    def update_pct(names, vars_, labels, enabled):
        total = sum(vars_[n].get() for n in names)
        for n in names:
            v = vars_[n].get()
            labels[n].config(text=("%d%%" % round(100.0 * v / total)) if total > 0 else "0%",
                             fg="black" if (v > 0 and enabled) else "gray")

    def update_labels(*_):
        spin_count.config(state="disabled" if inf.get() else "normal")
        update_pct(TYPES, mix, pct, True)
        update_pct(WEAPONS, wmix, wpct, weap.get())
        for w in WEAPONS:
            wscales[w].config(state="normal" if weap.get() else "disabled")

    def changed(*_):
        update_labels()
        if not loading[0]:
            dirty.config(text="unsaved changes - press Apply")

    def set_ui(s):
        loading[0] = True
        inf.set(s["Infinite"])
        count.set(clamp(s["Count"], 1, 999))
        maxat.set(clamp(s["MaxAtOnce"], 1, 99))
        weap.set(s["Weapons"])
        keep.set(s["KeepBodies"])
        for t in TYPES:
            mix[t].set(clamp(s["Mix"][t], 0, 100))
        for w in WEAPONS:
            wmix[w].set(clamp(s["WeaponMix"][w], 0, 100))
        loading[0] = False
        update_labels()

    def apply():
        if sum(mix[t].get() for t in TYPES) == 0:
            status.config(text="Set at least one enemy type above 0.", fg="red")
            local_error[0] = True
            return
        s = {"Infinite": inf.get(), "Count": safe_int(count, 1, 999, 50), "MaxAtOnce": safe_int(maxat, 1, 99, 8),
             "Weapons": weap.get(), "KeepBodies": keep.get(),
             "Mix": {t: mix[t].get() for t in TYPES}, "WeaponMix": {w: wmix[w].get() for w in WEAPONS}}
        try:
            write_settings(s)
        except OSError as e:
            status.config(text="Could not save: %s" % e, fg="red")
            local_error[0] = True
            return
        local_error[0] = False
        dirty.config(text="")
        status.config(text="Saved - waiting for the mod (needs the game running)...", fg="dark orange")

    def show_window():
        root.deiconify()
        try:                                  # re-assert "on top" so the window manager raises it again
            root.attributes("-topmost", False)
            root.attributes("-topmost", True)
        except tk.TclError:
            pass
        root.lift()
        root.focus_force()

    seen_game = [False]
    poll_job = [None]
    started = time.time()
    with_game = "--minimized" in sys.argv     # started from the Steam launch option, next to the game

    def close_app():
        if poll_job[0] is not None:
            try:
                root.after_cancel(poll_job[0])   # no "invalid command name" message on exit
            except tk.TclError:
                pass
        root.destroy()

    def poll_status():
        age = heartbeat_age()
        # only a heartbeat written AFTER this window started counts (an old status.txt from the last session doesn't)
        if age is not None and age < GAME_RUNNING_AGE and time.time() - age > started - 1:
            seen_game[0] = True
        elif seen_game[0] and (age is None or age > AUTO_QUIT_AGE):
            close_app()                       # Sifu exited: close with it
            return
        elif with_game and not seen_game[0] and time.time() - started > NO_GAME_TIMEOUT:
            close_app()                       # started with the game, but Sifu never started (or the mod never loaded)
            return
        if os.path.exists(REQUEST):          # F6 / card selected in game, or a second start
            try:
                os.remove(REQUEST)
            except OSError:
                pass
            show_window()
        if not local_error[0]:
            try:
                with open(STATUS, "r", encoding="utf-8", errors="replace") as fh:
                    line = fh.read().strip()
                color = "dark green" if "APPLIED" in line else ("red" if "ERROR" in line else "dark orange")
                status.config(text="Mod: " + line, fg=color)
            except OSError:
                status.config(text="Mod: no answer yet (start Sifu)", fg="gray")
        poll_job[0] = root.after(1000, poll_status)

    for v in [inf, count, maxat, weap, keep] + list(mix.values()) + list(wmix.values()):
        v.trace_add("write", changed) if hasattr(v, "trace_add") else v.trace("w", changed)

    set_ui(read_settings())
    root.bind("<Return>", lambda e: apply())
    root.protocol("WM_DELETE_WINDOW", close_app)   # close button / Alt+F4: a normal close (only stops the timer cleanly)
    if with_game:
        root.iconify()                             # start minimised; F6 in game brings it up
    poll_status()
    root.mainloop()


if __name__ == "__main__":
    if "--install-launcher" in sys.argv:
        install_launcher()
    else:
        main()
