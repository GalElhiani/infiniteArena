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

TYPES = ["Servant", "Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple"]
# stronger variants (2026-12-19): every type except the Servant has an Adv and a mini-boss version. Saved per mode:
# AdvPct / MiniPct = % of that type, AdvNum / MiniNum = their own numbers, next to Exact = the regular ones. The mod can use 5 of them at once.
TIER_TYPES = ["Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple"]
TIER_TABLES = ["AdvPct", "MiniPct", "AdvNum", "MiniNum"]
MAX_TIERS = 5
# bosses (2026-12-25): name in the file -> name on screen. All of them fight at once. Each boss kind uses one of the same 5 places as the
# Adv / mini-boss kinds.
BOSSES = ["Fajar", "Sean", "Kuroki", "Fengjie", "Yang"]
BOSS_TEXT = {"Fajar": "Fajar", "Sean": "Sean", "Kuroki": "Kuroki", "Fengjie": "Jinfeng", "Yang": "Yang"}
MAX_BOSSES = 60          # spawn points: club 60, the Rain 72
# maps (2026-12-25): name in the file -> name on screen. The one Custom Level slot in the Arenas menu opens the chosen map.
MAPS = ["club", "rain"]
MAP_TEXT = {"club": "The Club", "rain": "The Rain"}
WEAPONS = ["Bottle", "WoodenStick", "WoodBat", "BoStaff", "MetalBat", "Knife", "Machete"]
WEAPON_TEXT = {"Bottle": "Bottle", "WoodenStick": "Wooden stick", "WoodBat": "Wooden bat", "BoStaff": "Bo staff",
               "MetalBat": "Metal bat", "Knife": "Knife (kodachi)", "Machete": "Machete"}
DEFAULTS = {"Infinite": True, "Count": 50, "MaxAtOnce": 8, "Weapons": True, "KeepBodies": False, "MixMode": "percent",
            "Mix": {"Servant": 40, "Grunt": 25, "Flashkick": 15, "BigGuy": 10, "Bodyguard": 10, "Firedisciple": 0},
            "Exact": {"Servant": 4, "Grunt": 2, "Flashkick": 1, "BigGuy": 1, "Bodyguard": 0, "Firedisciple": 0},
            "WeaponMix": {"Bottle": 15, "WoodenStick": 15, "WoodBat": 15, "BoStaff": 15, "MetalBat": 15, "Knife": 15, "Machete": 10}}
DEFAULTS.update({"Map": "club", "BossMode": False, "BossStyle": "full", "BossJoin": False, "Bosses": {_b: 0 for _b in BOSSES}})
for _k in TIER_TABLES:
    DEFAULTS[_k] = {_t: 0 for _t in TIER_TYPES}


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
         "Weapons": DEFAULTS["Weapons"], "KeepBodies": DEFAULTS["KeepBodies"], "MixMode": DEFAULTS["MixMode"],
         "Mix": dict(DEFAULTS["Mix"]), "Exact": dict(DEFAULTS["Exact"]), "WeaponMix": dict(DEFAULTS["WeaponMix"])}
    for k in TIER_TABLES:
        s[k] = dict(DEFAULTS[k])
    s.update({"Map": "club", "BossMode": False, "BossStyle": "full", "BossJoin": False, "Bosses": dict(DEFAULTS["Bosses"])})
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
    m = re.search(r'(?m)^\s*MixMode\s*=\s*"(percent|exact)"', txt)
    if m:
        s["MixMode"] = m.group(1)
    m = re.search(r'(?m)^\s*Map\s*=\s*"(\w+)"', txt)
    if m and m.group(1) in MAPS:
        s["Map"] = m.group(1)
    for key in ("BossMode", "BossJoin"):
        m = re.search(r"(?m)^[^-\n]*\b" + key + r"\s*=\s*(true|false)", txt)
        if m:
            s[key] = (m.group(1) == "true")
    m = re.search(r'(?m)^[^-\n]*\bBossStyle\s*=\s*"(full|single)"', txt)
    if m:
        s["BossStyle"] = m.group(1)
    block = re.search(r"(?ms)^\s*Bosses\s*=\s*\{([^}]*)\}", txt)
    if block:
        for b in BOSSES:
            m = re.search(r"\b" + b + r"\s*=\s*(\d+)", block.group(1))
            if m:
                s["Bosses"][b] = int(m.group(1))
    # the type names appear in both Mix and Exact: read each table's own block
    for key in ["Mix", "Exact"] + TIER_TABLES:
        block = re.search(r"(?ms)^\s*" + key + r"\s*=\s*\{([^}]*)\}", txt)
        if not block:
            continue
        for t in s[key]:
            m = re.search(r"(?m)^\s*" + t + r"\s*=\s*(\d+)", block.group(1))
            if m:
                s[key][t] = int(m.group(1))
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
        '    Map       = "%s",  -- "club" or "rain"' % s["Map"],
        "    Infinite  = %s," % b(s["Infinite"]),
        "    Count     = %d," % s["Count"],
        "    MaxAtOnce = %d," % s["MaxAtOnce"],
        "    Weapons   = %s,   -- each enemy only gets weapons it uses in the game" % b(s["Weapons"]),
        "    KeepBodies = %s,  -- dead enemies stay in the level" % b(s["KeepBodies"]),
        '    MixMode   = "%s",  -- "percent" = use Mix, "exact" = use Exact' % s["MixMode"],
        '    -- boss mode: these bosses all fight at once. BossStyle "full" = 2 phases, "single" = one.'
        " BossJoin = the regular enemies come too.",
        "    BossMode  = %s," % b(s["BossMode"]),
        '    BossStyle = "%s",' % s["BossStyle"],
        "    BossJoin  = %s," % b(s["BossJoin"]),
        "    Bosses = {   -- Fengjie = Jinfeng"]
    lines += ["        %-12s = %d," % (n, s["Bosses"][n]) for n in BOSSES]
    lines += [
        "    },",
        "    -- share of each enemy type (turned into percentages). 0 = type off.",
        "    Mix = {"]
    lines += ["        %-12s = %d," % (t, s["Mix"][t]) for t in TYPES]
    lines += ["    },", "    -- exact number of REGULAR enemies of each type (stronger ones: AdvNum / MiniNum)."
                       " With Infinite = how many fight at once, else = in total.", "    Exact = {"]
    lines += ["        %-12s = %d," % (t, s["Exact"][t]) for t in TYPES]
    lines += ["    },", "    -- stronger variants. Pct = % of that type (percent mode; the rest are regular), Num = their own number"
                       " (exact mode)."]
    for k in TIER_TABLES:
        lines += ["    %s = {" % k] + ["        %-12s = %d," % (t, s[k][t]) for t in TIER_TYPES] + ["    },"]
    lines += ["    -- share of each weapon (turned into percentages). 0 = weapon off.", "    WeaponMix = {"]
    lines += ["        %-12s = %d," % (w, s["WeaponMix"][w]) for w in WEAPONS]
    lines += ["    },", "}"]
    return "\n".join(lines) + "\n"


def tier_error(s):
    """what's wrong with the stronger-variant numbers ("" = fine)"""
    is_exact = s["MixMode"] == "exact"
    suffix, used = ("Num" if is_exact else "Pct"), 0
    for t in TIER_TYPES:
        adv, mini = s["Adv" + suffix][t], s["Mini" + suffix][t]
        if not is_exact and adv + mini > 100:
            return "%s: Adv %% + mini-boss %% can't be more than 100." % t
        if is_exact or s["Mix"][t] > 0:
            used += (adv > 0) + (mini > 0)
    if s["BossMode"]:
        kinds = sum(1 for n in BOSSES if s["Bosses"][n] > 0)
        if used + kinds > MAX_TIERS:
            return ("Only %d special kinds fit at once: you chose %d bosses + %d Adv / mini-boss kinds. Remove some, or untick"
                    " 'Join in'." % (MAX_TIERS, kinds, used))
    if used > MAX_TIERS:
        return ("The game has room for %d stronger kinds at once (you chose %d). Set some Adv or mini-boss boxes to 0."
                % (MAX_TIERS, used))
    return ""


def settings_error(s):
    """what's wrong with the settings ("" = fine). The regular enemies only count when they are used."""
    if s["BossMode"]:
        n = sum(s["Bosses"].values())
        if n == 0:
            return "Boss mode is on: choose at least one boss."
        if n > MAX_BOSSES:
            return "The arena has %d spawn points: choose at most %d bosses (now %d)." % (MAX_BOSSES, MAX_BOSSES, n)
        if not s["BossJoin"]:
            return ""
    if s["MixMode"] == "exact":
        total = sum(s["Exact"].values()) + sum(s["AdvNum"].values()) + sum(s["MiniNum"].values())
    else:
        total = sum(s["Mix"].values())
    if total == 0:
        return "Set at least one enemy type above 0."
    return tier_error(s)


def write_settings(s):
    tmp = SETTINGS + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(settings_text(s))
    os.replace(tmp, SETTINGS)   # the mod never sees a half-written file


# ---------- window ----------
def main():
    try:
        import tkinter as tk
        from tkinter import ttk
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
    exact = {t: tk.IntVar() for t in TYPES}
    mode = tk.StringVar(value="percent")      # "percent" (sliders) or "exact" (a number per type), 2026-12-17
    wmix = {w: tk.IntVar() for w in WEAPONS}
    tiers = {(k, t): tk.IntVar() for k in TIER_TABLES for t in TIER_TYPES}
    tier_spins = {}
    reg_labels = {}      # percent mode: what is left over for regular ones ("65% regular")
    pct, wpct, wscales, scales, spins = {}, {}, {}, {}, {}
    boss_mode = tk.BooleanVar()
    boss_join = tk.BooleanVar()
    boss_style = tk.StringVar(value="full")
    boss_num = {b: tk.IntVar() for b in BOSSES}

    game_map = tk.StringVar(value=MAP_TEXT["club"])      # the map, above the tabs
    f = tk.Frame(root)
    f.grid(row=0, column=0, sticky="w", padx=12, pady=(8, 2))
    tk.Label(f, text="MAP", font=bold).pack(side="left")
    ttk.Combobox(f, textvariable=game_map, values=[MAP_TEXT[m] for m in MAPS], state="readonly", width=14).pack(side="left", padx=8)
    tk.Label(f, text="for the Custom Level slot in the Arenas menu", fg="gray").pack(side="left")

    tabs = ttk.Notebook(root)
    tabs.grid(row=1, column=0, sticky="nsew", padx=4, pady=4)
    page = tk.Frame(tabs)            # the existing settings
    boss_page = tk.Frame(tabs)
    tabs.add(page, text="Enemies")
    tabs.add(boss_page, text="Bosses")

    row = 0
    tk.Label(page, text="ENEMY COUNT", font=bold).grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    row += 1
    f = tk.Frame(page)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=16)
    tk.Checkbutton(f, text="Infinite", variable=inf).pack(side="left")
    tk.Label(f, text="  or exactly").pack(side="left")
    spin_count = tk.Spinbox(f, from_=1, to=999, width=5, textvariable=count)
    spin_count.pack(side="left", padx=4)
    count_hint = tk.Label(f, text="enemies (then the arena ends)")
    count_hint.pack(side="left")

    row += 1
    f = tk.Frame(page)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="FIGHTING AT ONCE", font=bold).pack(side="left")
    spin_max = tk.Spinbox(f, from_=1, to=999, width=4, textvariable=maxat)
    spin_max.pack(side="left", padx=6)
    max_hint = tk.Label(f, text="enemies (at least 1)")
    max_hint.pack(side="left")

    def add_bar(r, text, var, labels, name):
        tk.Label(page, text=text, width=14, anchor="w").grid(row=r, column=0, sticky="w", padx=(16, 0))
        sc = tk.Scale(page, from_=0, to=100, orient="horizontal", length=240, showvalue=False, variable=var, resolution=1)
        sc.grid(row=r, column=1)
        lab = tk.Label(page, text="0%", width=5, anchor="e")
        lab.grid(row=r, column=2, padx=(0, 12))
        labels[name] = lab
        return sc

    row += 1
    f = tk.Frame(page)
    f.grid(row=row, column=0, columnspan=3, sticky="we", padx=12, pady=(10, 2))
    tk.Label(f, text="ENEMY MIX", font=bold).pack(side="left")
    btn_mode = tk.Button(f, text="Switch to exact numbers",
                         command=lambda: mode.set("percent" if mode.get() == "exact" else "exact"))
    btn_mode.pack(side="right")
    lab_reg = tk.Label(f, text="", font=bold)     # "Regular" above the number boxes in exact mode
    lab_reg.pack(side="left", padx=(28, 0))
    lab_adv = tk.Label(page, text="Adv", font=bold, width=7)
    lab_adv.grid(row=row, column=3, sticky="s")
    lab_mini = tk.Label(page, text="Mini-boss", font=bold, width=11)
    lab_mini.grid(row=row, column=4, sticky="s", padx=(0, 12))
    for t in TYPES:
        row += 1
        scales[t] = add_bar(row, t, mix[t], pct, t)
        spins[t] = tk.Spinbox(page, from_=0, to=999, width=5, textvariable=exact[t])
        spins[t].grid(row=row, column=1, sticky="w")
        spins[t].grid_remove()          # shown in exact mode instead of the slider
        if t in TIER_TYPES:
            reg_labels[t] = tk.Label(page, text="", fg="gray", width=12, anchor="w")
            reg_labels[t].grid(row=row, column=5, padx=(0, 8))
            for k in TIER_TABLES:       # the % pair and the number pair share the same cells, one pair is shown
                sb = tk.Spinbox(page, from_=0, to=100 if k.endswith("Pct") else 999, increment=5 if k.endswith("Pct") else 1,
                                width=5, textvariable=tiers[(k, t)])
                sb.grid(row=row, column=3 if k.startswith("Adv") else 4)
                tier_spins[(k, t)] = sb

    row += 1
    f = tk.Frame(page)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="WEAPONS", font=bold).pack(side="left")
    tk.Checkbutton(f, text="On (only enemies that use them in the game)", variable=weap).pack(side="left", padx=8)
    for w in WEAPONS:
        row += 1
        wscales[w] = add_bar(row, WEAPON_TEXT[w], wmix[w], wpct, w)

    row += 1
    f = tk.Frame(page)
    f.grid(row=row, column=0, columnspan=3, sticky="w", padx=12, pady=(10, 2))
    tk.Label(f, text="OTHER", font=bold).pack(side="left")
    tk.Checkbutton(f, text="Keep dead enemies (bodies stay in the level)", variable=keep).pack(side="left", padx=8)

    # ---------- Bosses tab ----------
    f = tk.Frame(boss_page)
    f.pack(anchor="w", padx=12, pady=(10, 2))
    tk.Checkbutton(f, text="BOSS MODE", font=bold, variable=boss_mode).pack(side="left")
    tk.Label(f, text="fight the bosses below (off = only the Enemies tab counts)").pack(side="left")
    tk.Label(boss_page, text="BOSSES", font=bold).pack(anchor="w", padx=12, pady=(10, 2))
    f = tk.Frame(boss_page)
    f.pack(anchor="w", padx=16)
    for i, b in enumerate(BOSSES):
        tk.Label(f, text=BOSS_TEXT[b], width=12, anchor="w").grid(row=i, column=0, sticky="w")
        tk.Spinbox(f, from_=0, to=MAX_BOSSES, width=5, textvariable=boss_num[b]).grid(row=i, column=1, pady=3)
    boss_sum = tk.Label(boss_page, text="")
    boss_sum.pack(anchor="w", padx=16, pady=(4, 0))
    f = tk.Frame(boss_page)
    f.pack(anchor="w", padx=12, pady=(12, 2))
    tk.Label(f, text="FIGHT", font=bold).pack(side="left", padx=(0, 12))
    tk.Radiobutton(f, text="Full fight (2 phases)", variable=boss_style, value="full").pack(side="left")
    tk.Radiobutton(f, text="One phase", variable=boss_style, value="single").pack(side="left")
    # the same variable as "Infinite" on the Enemies tab
    tk.Checkbutton(boss_page, text="Infinite: a beaten boss is replaced by a new one (same setting as on the Enemies tab)",
                   variable=inf).pack(anchor="w", padx=12)
    tk.Label(boss_page, text="REGULAR ENEMIES", font=bold).pack(anchor="w", padx=12, pady=(14, 2))
    tk.Checkbutton(boss_page, text="Join in, as set on the Enemies tab", variable=boss_join).pack(anchor="w", padx=12)
    join_hint = tk.Label(boss_page, text="", fg="gray", wraplength=520, justify="left")
    join_hint.pack(anchor="w", padx=16)

    # ---------- below the tabs ----------
    row = 1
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

    def type_sum(t):         # exact mode: regular + Adv + mini-boss of one type
        n = safe_int(exact[t], 0, 999, 0)
        if t in TIER_TYPES:
            n += safe_int(tiers[("AdvNum", t)], 0, 999, 0) + safe_int(tiers[("MiniNum", t)], 0, 999, 0)
        return n

    def exact_sum():
        return sum(type_sum(t) for t in TYPES)

    def update_boss_labels():
        n = sum(safe_int(boss_num[b], 0, MAX_BOSSES, 0) for b in BOSSES)
        tabs.tab(boss_page, text="Bosses (ON)" if boss_mode.get() else "Bosses")
        boss_sum.config(text="1 boss" if n == 1 else "%d bosses, all fighting at once" % n)
        if boss_join.get():
            at = exact_sum() if mode.get() == "exact" and inf.get() else safe_int(maxat, 1, 999, 8)
            join_hint.config(text="Up to %d regular enemies fight next to the bosses. Bosses, Adv and mini-boss enemies share %d"
                                  " places (one per kind)." % (at, MAX_TIERS))
        else:
            join_hint.config(text="Off: only the bosses come.")

    def update_labels(*_):
        update_boss_labels()
        is_exact = mode.get() == "exact"
        is_inf = inf.get()
        total = exact_sum()
        btn_mode.config(text="Switch to percentages" if is_exact else "Switch to exact numbers")
        for t in TYPES:
            if is_exact:
                scales[t].grid_remove(); spins[t].grid()
            else:
                spins[t].grid_remove(); scales[t].grid()
        lab_reg.config(text="Regular" if is_exact else "")
        for t in TIER_TYPES:
            left = 100 - safe_int(tiers[("AdvPct", t)], 0, 100, 0) - safe_int(tiers[("MiniPct", t)], 0, 100, 0)
            show = not is_exact and left < 100 and mix[t].get() > 0
            reg_labels[t].config(text="" if not show else ("over 100%" if left < 0 else "%d%% regular" % left))
        lab_adv.config(text="Adv" if is_exact else "Adv %")
        lab_mini.config(text="Mini-boss" if is_exact else "Mini-boss %")
        for (k, _t), sb in tier_spins.items():
            if k.endswith("Num") == is_exact:
                sb.grid()
            else:
                sb.grid_remove()
        # exact numbers decide "fighting at once" (infinite) or the enemy count (fixed): show their sum there
        # never write the sum INTO the boxes (that overwrote the user's own values when Infinite was toggled, 2026-12-17):
        # the derived box is hidden and its label shows the sum in its place
        count_from_sum = is_exact and not is_inf
        max_from_sum = is_exact and is_inf
        spin_count.config(state="disabled" if is_inf else "normal")
        for spin, hint, from_sum, normal_text in ((spin_count, count_hint, count_from_sum, "enemies (then the arena ends)"),
                                                  (spin_max, max_hint, max_from_sum, "enemies (at least 1)")):
            if from_sum:
                spin.pack_forget()
                hint.config(text="%d enemies (sum of the numbers below)" % total)
            else:
                if not spin.winfo_manager():
                    spin.pack(side="left", padx=4 if spin is spin_count else 6, before=hint)
                hint.config(text=normal_text)
        if is_exact:
            what = "at once" if is_inf else "in total"
            for t in TYPES:
                pct[t].config(text=what, width=8, fg="black" if type_sum(t) > 0 else "gray")
        else:
            for t in TYPES:
                pct[t].config(width=5)
            update_pct(TYPES, mix, pct, True)
        update_pct(WEAPONS, wmix, wpct, weap.get())
        for w in WEAPONS:
            wscales[w].config(state="normal" if weap.get() else "disabled")

    def changed(*_):
        update_labels()
        if not loading[0]:
            dirty.config(text="unsaved changes - press Apply")

    def boss_changed(b):         # choosing a boss switches boss mode on
        if not loading[0] and safe_int(boss_num[b], 0, MAX_BOSSES, 0) > 0:
            boss_mode.set(True)
        changed()

    def set_ui(s):
        loading[0] = True
        game_map.set(MAP_TEXT[s["Map"]])
        boss_mode.set(s["BossMode"])
        boss_join.set(s["BossJoin"])
        boss_style.set(s["BossStyle"])
        for b in BOSSES:
            boss_num[b].set(clamp(s["Bosses"][b], 0, MAX_BOSSES))
        inf.set(s["Infinite"])
        count.set(clamp(s["Count"], 1, 999))
        maxat.set(clamp(s["MaxAtOnce"], 1, 999))
        weap.set(s["Weapons"])
        keep.set(s["KeepBodies"])
        mode.set(s.get("MixMode", "percent"))
        for t in TYPES:
            mix[t].set(clamp(s["Mix"][t], 0, 100))
            exact[t].set(clamp(s["Exact"][t], 0, 999))
        for (k, t), var in tiers.items():
            var.set(clamp(s[k][t], 0, 100 if k.endswith("Pct") else 999))
        for w in WEAPONS:
            wmix[w].set(clamp(s["WeaponMix"][w], 0, 100))
        loading[0] = False
        update_labels()

    def apply():
        s = {"Infinite": inf.get(), "Count": safe_int(count, 1, 999, 50), "MaxAtOnce": safe_int(maxat, 1, 999, 8),
             "Weapons": weap.get(), "KeepBodies": keep.get(), "MixMode": mode.get(),
             "Mix": {t: mix[t].get() for t in TYPES}, "Exact": {t: safe_int(exact[t], 0, 999, 0) for t in TYPES},
             "WeaponMix": {w: wmix[w].get() for w in WEAPONS},
             "Map": next((m for m in MAPS if MAP_TEXT[m] == game_map.get()), "club"),
             "BossMode": boss_mode.get(), "BossStyle": boss_style.get(), "BossJoin": boss_join.get(),
             "Bosses": {b: safe_int(boss_num[b], 0, MAX_BOSSES, 0) for b in BOSSES}}
        for k in TIER_TABLES:
            s[k] = {t: safe_int(tiers[(k, t)], 0, 100 if k.endswith("Pct") else 999, 0) for t in TIER_TYPES}
        err = settings_error(s)
        if err:
            status.config(text=err, fg="red")
            local_error[0] = True
            return
        try:
            write_settings(s)
        except OSError as e:
            status.config(text="Could not save: %s" % e, fg="red")
            local_error[0] = True
            return
        local_error[0] = False
        # show exactly what was saved (an emptied box was saved as its fallback value, but stayed blank on screen)
        count.set(s["Count"]); maxat.set(s["MaxAtOnce"])
        for t in TYPES:
            exact[t].set(s["Exact"][t])
        for (k, t), var in tiers.items():
            var.set(s[k][t])
        for b in BOSSES:
            boss_num[b].set(s["Bosses"][b])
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

    for b in BOSSES:
        cb = (lambda *_, n=b: boss_changed(n))
        boss_num[b].trace_add("write", cb) if hasattr(boss_num[b], "trace_add") else boss_num[b].trace("w", cb)
    for v in [game_map, inf, count, maxat, weap, keep, mode, boss_mode, boss_join, boss_style] + list(mix.values()) + list(exact.values()) + list(tiers.values()) + list(wmix.values()):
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
