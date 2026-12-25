# Builds the "Custom Level" pak mod from the game's original assets (extracted to work/extracted, as JSON in work/json).
#  1. New challenge  /Game/Blueprints/Arena/Challenges/Custom/CustomLevel_Wave  = copy of TheDanceFloor_CHAL04A_HardPoint
#     (despite its name it's a WAVE challenge: wave objective, automatic waves, its own director + spawners on the Dancefloor,
#     and an enemy bank with all 6 normal enemy types). Its first wave becomes our endless custom mix.
#  2. BP_ArenaSettings: card CARD_TAG, slot CARD_SLOT -> our challenge (the menu has a fixed 24 cards x 5 slots).
# Run via build.sh (build + pack + install).
#
# History: v2/v3 were based on the capture-point layout CHAL01A -> its director never started our wave.
import json, copy, os

W = os.path.dirname(os.path.abspath(__file__))
J = os.path.join(W, "json")

# ---------------- settings you may change ----------------
# Enemy mix of the endless wave: (type, count, max at once). count -1 = infinite (the game's own setting).
# Types available on this map's bank: Servant, Grunt, BigGuy, Flashkick, Bodyguard, Firedisciple.
# ALL six types are always in the pak (so the Lua settings window can switch any of them on/off live).
# These are only the defaults; the Lua mod overwrites counts / max at once before each run from customlevel.lua.
ENEMIES = [
    ("Servant",      -1, 4),
    ("Grunt",        -1, 2),
    ("Flashkick",    -1, 1),
    ("BigGuy",       -1, 1),
    ("Bodyguard",     0, 0),
    ("Firedisciple",  0, 0),
]
# Stronger variants (2026-12-19): "Adv" and "Mini" (mini-boss) tiers of the normal enemies = the game's own arena scenarios.
# A wave counts enemies per EAIArchetype slot only, so each tier in use needs its own slot: the 5 boss slots 7-11 are free.
# The pak's default gives the slots to the Mini tiers; the Lua mod re-assigns a slot by writing m_eAIArchetype of a tier's bank row.
# The game REBUILDS the bank (CompositeDataTable) from its parent tables at load: a row that's only in the bank itself is dropped
# (why the old Super Grunt never spawned). So the tier rows live in our own parent table TIER_BANK.
TIER_SLOTS = ["Fajar", "Sean", "Kuroki", "Fengjie", "Yang"]     # EAIArchetype 7-11
TIER_MASK_BITS = sum(1 << n for n in range(7, 12))              # added to every wave spawner's m_iArchetypesMask
_ARCH = "/Game/DB/AI/Archetypes/%s/_Arena/Generic/%s"
TIERS = [   # type, bank row whose characters are used, scenario folder, Adv scenario, mini-boss scenario (the game's own spelling)
    ("Grunt",        "H2_Club_Grunt",  "Grunt",        "Grunt_Scenario_ArenaAdv",        "Grunt_Scenario_ArenaMiniboss"),
    ("Flashkick",    "H2_Club_FK",     "FlashKick",    "FlashKick_Scenario_ArenaAdv",    "FlashKick_Scenario_ArenaMiniboss"),
    ("BigGuy",       "H2_Club_BigGuy", "BigGuy",       "BigGuy_Scenario_ArenaAdv",       "BigGuy_Scenario_ArenaMiniboss"),
    ("Bodyguard",    "H2_Fighter_BG",  "Bodyguard",    "Bodyguard_Scenario_ArenaAdv",    "Bodyguard_Scenario_ArenaMiniboss"),
    ("Firedisciple", "H2_Fighter_FD",  "FireDisciple", "FireDisciple_Scenario_ArenaAdv", "FireDisciple_Scenario_ArenaMiniBoss"),
]
# Bosses (Phase 5, 2026-12-25): the game's own arena versions, two rows each in the same tier table: CL_<Boss>_Full (2 phases, as in
# Red Room 10; its own scenario set shows the health bar above the boss, the plain "_Arena" set shows it at the top of the screen) and CL_<Boss>_Single (1 phase, as in Red Room 8). They have no slot (None) until the Lua mod gives them one (7-11).
# (boss, name of its dead-body copy, weapon it carries in the one-phase version). Fengjie = Jinfeng.
BOSSES = [
    ("Fajar",   "None", None),
    ("Sean",    "Impostor_BossH2_BP_Sean_Phase01_C_0", None),
    ("Kuroki",  "Impostor_BossH3_BP_Kuroki_Base_C_0",
        ("BP_KurokiTriStaff_C", "/Game/Blueprints/LDIngredients/Weapons/TwoHandedFamily/TriStaff/BP_KurokiTriStaff")),
    ("Fengjie", "Impostor_BossH4_BP_Fengjie_Base_C_0", None),
    ("Yang",    "Impostor_BossH5_BP_Yang_Base_C_0", None),
]
TIER_BANK = "Bank_CustomLevel_Tiers"
BANK_DIR = "/Game/DB/Arena/ArchetypeBanks/TheDancefloor_Banks/"
# Weapon pool given to every enemy type: (class, package path, number). The Lua mod sets the numbers to 0 for "weapons off".
WEAPON_NUMBER = 50
WEAPONS = [
    ("BP_Throwable_Bottle_C",   "/Game/Blueprints/LDIngredients/Weapons/MakeShift_OneHandedFamily/Bottle/BP_Throwable_Bottle"),
    ("BP_Weapon_WoodenStick_C", "/Game/Blueprints/LDIngredients/Weapons/BatFamily/WoodenStick/BP_Weapon_WoodenStick"),
    ("BP_Weapon_WoodBat_C",     "/Game/Blueprints/LDIngredients/Weapons/BatFamily/WoodBat/BP_Weapon_WoodBat"),
    ("BP_Weapon_BoStaff_C",     "/Game/Blueprints/LDIngredients/Weapons/TwoHandedFamily/Staff/Staff/BP_Weapon_BoStaff"),
    ("BP_Weapon_MetalBat_C",    None),   # package path read from CHAL06
    # v1.1: knives (no Dancefloor challenge uses them; the imports are built from the bottle's import pair)
    ("BPWeapon_Kodachi_C",      "/Game/Blueprints/LDIngredients/Weapons/BladeFamily/Kodachi/BPWeapon_Kodachi"),
    ("BP_Weapon_Machete_C",     "/Game/Blueprints/LDIngredients/Weapons/BladeFamily/Machete/BP_Weapon_Machete"),
]
WEAPON_FREQUENCY = (1, 2)           # m_iWeaponSpawnFrequency range used by the game's own weapon waves (CHAL02)
MIN_MAX_IN_COMBAT = (6, 8)          # enemies in combat at once (min, max). CHAL04A uses 8..8.
# Challenge modifiers ("cheats") to keep. Every arena challenge has the first two. The template CHAL04A also offers:
#   Cheat.GoldenBat (golden bat weapon), Cheat.UnlimitedThreats (no limit on attackers), Cheat.LargeHitboxes,
#   Cheat.DamageHealthOnly, Cheat.MCNoHealthRegen (no health regen)
MODIFIERS = ["Cheat.UnlockAllSkills", "Cheat.UnlockAllShrineEffects"]
OPENING_FIGHT = False               # False = no placed opening fight; only the customized enemies (user request 2026-11-26)
# every wave spawner of a layout is copied M['copies'] times: club 12 x 5 = 60 spawn points, the Rain 18 x 4 = 72
SPAWN_STAGGER = 0.75                                 # seconds: clone c of a spawner has m_fSpawnDelay (c+1) x this
CARD_TAG  = "Arena.Batch.16"        # host card: first Dragon card (0 stars). NOT Batch.24 (Red Room, the user's favourite)
# One entry per map (2026-12-25). Each map is built from one of ITS OWN wave challenges ("template") and gets its own copies:
#   challenge = our new challenge's name (.../Challenges/Custom/). Only the club's is in the menu (CARD_SLOT); the club's challenge class
#     holds a reference to the others, so they are loaded too, and the Lua mod points the menu slot at the map chosen in the settings window,
#   layout / custom_layout / layout_dir = the template's sublevel and our copy (same folder), main_map = the persistent map that lists
#     the layouts it can stream in, wave = which of the template's waves is copied,
#   start_fight = the placed fight in the layout that spawns by itself (switched off), or script = the layout's script starts it:
#     {part of the event function's name: (entry point in the original, entry point in our copy)},
#   spawners_from = the shared level that holds the wave spawners (they're copied into our layout; the shared level stays untouched),
#   bank / custom_bank = the template's enemy bank and our own, bank_json + bank_src + bank_src_dir = the bank ours is a copy of,
#   bank_parent = the name of one of its parent tables.
CARD_SLOT = 0                       # which of the card's 5 slots (0 = first) is Custom Level
TITLE = "Custom Level"              # the same on every map: the menu keeps showing the name it read first
DESC = "Your own fight (InfiniteArena mod). Press F6 for the settings and the map."
MAPS = [
    dict(name="club", challenge="CustomLevel_Wave", template="TheDanceFloor_CHAL04A_HardPoint", template_dir="H2_TheDanceFloor", wave=0,
         layout="Arena_TheDanceFloor_CHAL04A", custom_layout="Arena_TheDanceFloor_CustomLevel",
         layout_dir="/Game/Maps/TU_3/H2_Arenas/DanceFloor/LD/Challenges/", main_map="Arena_Dancefloor_Main", start_fight="BP_AiSituation_P",
         copies=4, bank="ArchetypeBank_TheDancefloor_CHAL04", custom_bank="ArchetypeBank_TheDancefloor_CustomLevel",
         bank_json="ArchetypeBank_CHAL04", bank_src="ArchetypeBank_TheDancefloor_CHAL04", bank_parent="Bank_H2_Club"),
    # The Rain, challenge 1. A layout's waves wait until its script calls BPF_SetRefillEnabled (its parameter is "refill right now", not on/off!).
    # Original: BeginPlay (346) spawns the first placed fight, calls that, and listens for "player gets control" (109), which does nothing (108).
    # Our copy: BeginPlay only listens (109); "player gets control" -> 827 = wait start_delay seconds, then switch the waves on (15).
    # So nobody comes during the camera intro. The volume event (275) wakes the placed fight: 108 = do nothing.
    # The enemies are the Snow Garden's (all 6 types; the Rain's own banks don't have them all with several looks).
    dict(name="rain", challenge="CustomLevel_Rain", template="TheRain_CHAL01_Wave", template_dir="H3_TheRain", wave=1,
         layout="Arena_TheRain_CHAL01", custom_layout="Arena_TheRain_CustomLevel",
         layout_dir="/Game/Maps/TU_3/H3_Arenas/TheRain/LD/Challenges/", main_map="Arena_TheRain_main",
         script={"ReceiveBeginPlay": (346, 109), "ControlGiven": (108, 827), "SCPlayerVolume_AlertDealer": (275, 108)},
         start_delay=(7.0, 2.0),        # seconds: (in the original's wait step, in ours)
         spawners_from="Arena_TheRain_lD",
         copies=3, bank="ArchetypeBank_TheRain_CHAL01", custom_bank="ArchetypeBank_TheRain_CustomLevel",
         bank_json="ArchetypeBank_TheSnowGarden_CHAL04", bank_src="ArchetypeBank_TheSnowGarden_CHAL04",
         bank_src_dir=("TheSnowGarden_Banks", "TheRain_Banks"), bank_parent="Bank_H3_Mafia"),
]
# ---------------------------------------------------------

def load(n): return json.load(open(os.path.join(J, n), encoding="utf-8"))
def save(o, n): json.dump(o, open(os.path.join(J, n), "w", encoding="utf-8"), indent=1)
def prop(lst, name): return next(p for p in lst if p["Name"] == name)

def set_text(p, key, s):
    p.update({"HistoryType": "Base", "TableId": None, "Namespace": "InfiniteArena",
              "CultureInvariantString": s, "Value": key})

# --- stronger variants: our own parent table with the Adv / Mini rows + our copy of the bank that lists it as a parent ---
def walk_set(o, name, value):
    n = 0
    if isinstance(o, dict):
        if o.get("Name") == name: o["Value"] = value; n += 1
        else:
            for v in o.values(): n += walk_set(v, name, value)
    elif isinstance(o, list):
        for v in o: n += walk_set(v, name, value)
    return n
def add_name(asset, *names):
    for x in names:
        if x not in asset["NameMap"]: asset["NameMap"].append(x)
def add_import(asset, like, pkg_path, obj_name):
    """copy the import `like` (and its package import) with a new package path / object name; returns the new import index"""
    src = next(x for x in asset["Imports"] if x["ObjectName"] == like and x["ClassName"] != "Package")
    pk = copy.deepcopy(asset["Imports"][-src["OuterIndex"] - 1]); pk["ObjectName"] = pkg_path
    asset["Imports"].append(pk); pidx = -len(asset["Imports"])
    ob = copy.deepcopy(src); ob["ObjectName"] = obj_name; ob["OuterIndex"] = pidx
    asset["Imports"].append(ob); add_name(asset, pkg_path, obj_name)
    return -len(asset["Imports"])

bank_txt = open(os.path.join(J, "ArchetypeBank_CHAL04.json"), encoding="utf-8").read()
tb = json.loads(bank_txt.replace("ArchetypeBank_TheDancefloor_CHAL04", TIER_BANK))
for x in tb["Imports"]:                                 # a plain DataTable, not a composite
    x["ObjectName"] = x["ObjectName"].replace("CompositeDataTable", "DataTable")
    x["ClassName"] = x["ClassName"].replace("CompositeDataTable", "DataTable")
add_name(tb, "DataTable", "Default__DataTable", "EAIArchetype::None", *["EAIArchetype::" + x for x in TIER_SLOTS])
te = tb["Exports"][0]
parents = [q["Value"] for q in prop(te["Data"], "ParentTables")["Value"]]
te["Data"] = [q for q in te["Data"] if q["Name"] != "ParentTables"]
src_rows = {r["Name"]: r for r in te["Table"]["Data"]}
tier_rows = []
for i, (typ, src_row, folder, adv, mini) in enumerate(TIERS):
    for tier, scen, slot in (("Mini", mini, TIER_SLOTS[i]), ("Adv", adv, "None")):
        have = [k for k, x in enumerate(tb["Imports"]) if x["ObjectName"] == scen and x["ClassName"] == "AIPhaseScenario"]
        idx = -have[0] - 1 if have else add_import(tb, "Grunt_Scenario_ArenaBase", _ARCH % (folder, scen), scen)
        row = copy.deepcopy(src_rows[src_row]); row["Name"] = "CL_%s_%s" % (typ, tier)
        add_name(tb, row["Name"])
        prop(row["Value"], "m_eAIArchetype")["Value"] = "EAIArchetype::" + slot
        if walk_set(row, "m_PhaseScenarios", idx) == 0: raise SystemExit("no scenario reference in row " + src_row)
        tier_rows.append(row)
LIKE_CLASS = "BP_AICharacter_Grunt_M_HD2_Barman_01_C"       # an enemy class import of the bank, used as the pattern
for boss, impostor, weapon in BOSSES:
    for style, cls_name, scen, scen_dir in (
            ("Full",   "BP_%s_Arena" % boss,         "%s_Scenario_Arena_RedRoom10" % boss, "Specific/RedRoom10/"),
            ("Single", "BP_%s_Arena_NoPhase" % boss, "%s_Scenario_Arena_RedRoom08" % boss, "Specific/RedRoom08/")):
        c_idx = add_import(tb, LIKE_CLASS, "/Game/Blueprints/AI/Bosses/%s/%s" % (boss, cls_name), cls_name + "_C")
        s_idx = add_import(tb, "Grunt_Scenario_ArenaBase", "/Game/DB/AI/Archetypes/%s/_Arena/%s%s" % (boss, scen_dir, scen), scen)
        row = copy.deepcopy(src_rows["H2_Club_Grunt"]); row["Name"] = "CL_%s_%s" % (boss, style)
        prop(row["Value"], "m_eAIArchetype")["Value"] = "EAIArchetype::None"
        plist = prop(row["Value"], "m_SpawnParams"); plist["Value"] = plist["Value"][:1]      # one character
        sv = plist["Value"][0]["Value"]
        prop(sv, "m_ParamsName")["Value"] = cls_name + "_C"
        prop(sv, "m_SpawningClass")["Value"] = c_idx
        if walk_set(sv, "m_PhaseScenarios", s_idx) != 3: raise SystemExit("boss row: scenario references not as expected")
        prop(sv, "m_CustomImpostorName")["Value"] = impostor
        if weapon and style == "Single":
            prop(sv, "m_carriedWeapon")["Value"] = add_import(tb, LIKE_CLASS, weapon[1], weapon[0])
        add_name(tb, row["Name"], impostor[:-2] if impostor.endswith("_0") else impostor)   # the name table holds it without the _0 number
        tier_rows.append(row)
te["Table"]["Data"] = tier_rows
te["SerializationBeforeSerializationDependencies"] = [d for d in te["SerializationBeforeSerializationDependencies"] if d not in parents]
used = []
for r in tier_rows:
    for sp in prop(r["Value"], "m_SpawnParams")["Value"]:
        for q in sp["Value"]:
            if q["Name"] in ("m_SpawningClass", "m_PhaseScenarios", "m_carriedWeapon") and q["Value"] < 0 and q["Value"] not in used: used.append(q["Value"])
te["CreateBeforeSerializationDependencies"] = used
save(tb, TIER_BANK + ".json")

def raw_import(asset, cls_pkg, cls_name, obj_name, outer):
    x = copy.deepcopy(asset["Imports"][0])
    x["ClassPackage"], x["ClassName"], x["ObjectName"], x["OuterIndex"] = cls_pkg, cls_name, obj_name, outer
    asset["Imports"].append(x); add_name(asset, cls_pkg, cls_name, obj_name)
    return -len(asset["Imports"])
def copy_spawners(src, lay, level_i, dlist, lay_full):
    """copy every wave spawner (+ its components) of the level `src` into the layout `lay`; the director then lists only these"""
    E, S = lay["Exports"], src["Exports"]
    add_name(lay, *src["NameMap"])
    def imp(i):         # the same import in the layout (added, with its outers, when it isn't there)
        x = src["Imports"][-i - 1]; outer = imp(x["OuterIndex"]) if x["OuterIndex"] else 0
        for k, y in enumerate(lay["Imports"]):
            if (y["ObjectName"], y["ClassName"], y["ClassPackage"], y["OuterIndex"]) == (x["ObjectName"], x["ClassName"], x["ClassPackage"], outer): return -k - 1
        y = copy.deepcopy(x); y["OuterIndex"] = outer; lay["Imports"].append(y); return -len(lay["Imports"])
    src_level = next(i for i, e in enumerate(S) if "LevelExport" in e["$type"]) + 1
    entry0 = copy.deepcopy(dlist[0]); del dlist[:]
    for s, e in enumerate(S, 1):
        if e["ClassIndex"] >= 0 or src["Imports"][-e["ClassIndex"] - 1]["ObjectName"] != "BP_AIWaveSpawner_C": continue
        group = [s] + [k for k, x in enumerate(S, 1) if x["OuterIndex"] == s]
        remap = {src_level: level_i + 1}; remap.update({g: len(E) + 1 + n for n, g in enumerate(group)})
        def ref(v): return 0 if v == 0 else imp(v) if v < 0 else remap[v]       # KeyError = it refers to something that isn't copied
        def fix(o):
            if isinstance(o, dict):
                if "ObjectPropertyData" in o.get("$type", "") and "Soft" not in o["$type"]: o["Value"] = ref(o["Value"])
                else: [fix(v) for v in o.values()]
            elif isinstance(o, list): [fix(v) for v in o]
        for g in group:
            c = copy.deepcopy(S[g - 1]); fix(c["Data"])
            for k in ("OuterIndex", "ClassIndex", "SuperIndex", "TemplateIndex"): c[k] = ref(c[k])
            for k in c:
                if k.endswith("Dependencies"): c[k] = [ref(v) for v in c[k]]
            E.append(c)
        E[level_i]["Actors"].append(remap[s]); E[level_i]["CreateBeforeSerializationDependencies"].append(remap[s])
        d = copy.deepcopy(entry0); d["Name"] = str(len(dlist))
        d["Value"]["AssetPath"]["AssetName"] = lay_full; d["Value"]["SubPathString"] = "PersistentLevel." + e["ObjectName"]
        dlist.append(d)
    add_name(lay, lay_full)
# ======================= 1. challenge (one per map) =======================
def build_map(M):
    TEMPLATE, CHALLENGE, LAYOUT, CUSTOM_LAYOUT, MAIN_MAP = M["template"], M["challenge"], M["layout"], M["custom_layout"], M["main_map"]
    LAYOUT_PATH, CUSTOM_LAYOUT_PATH = M["layout_dir"] + LAYOUT, M["layout_dir"] + CUSTOM_LAYOUT
    print("==== map: " + M["name"])
    txt = open(os.path.join(J, TEMPLATE + ".json"), encoding="utf-8").read()
    txt = txt.replace(M["template_dir"] + "/" + TEMPLATE, "Custom/" + CHALLENGE).replace(TEMPLATE, CHALLENGE)
    ch = json.loads(txt)
    for n in ("InfiniteArena", "Title", "Desc"):
        if n not in ch["NameMap"]: ch["NameMap"].append(n)

    cdo = ch["Exports"][1]["Data"]
    set_text(prop(cdo, "m_Title"), "Title", TITLE)
    set_text(prop(cdo, "m_Description"), "Desc", DESC)
    ch["Exports"][1]["Data"] = cdo = [p for p in cdo if p["Name"] not in ("m_bOverrideOutfit", "m_iOutfitIndex", "m_iAge")]   # m_iAge: Snow Garden CHAL04 starts at 65

    cheats = prop(cdo, "m_CheatsWithArgument")
    avail = [k["Value"][0]["Value"] for k, v in cheats["Value"]]
    unknown = [m for m in MODIFIERS if m not in avail]
    if unknown:
        raise SystemExit("modifiers not offered by the template: %s (available: %s)" % (unknown, ", ".join(avail)))
    cheats["Value"] = [kv for kv in cheats["Value"] if kv[0]["Value"][0]["Value"] in MODIFIERS]
    print("modifiers:", [kv[0]["Value"][0]["Value"] for kv in cheats["Value"]])

    waves = prop(prop(cdo, "m_RefillDescription")["Value"], "m_Waves")
    # bucket templates per enemy type, taken from all of the template's waves
    btmpl = {}
    for w in waves["Value"]:
        for b in prop(w["Value"], "m_ArchetypesBuckets")["Value"]:
            btmpl.setdefault(b[0]["Value"].split("::")[1], b)
    wave = copy.deepcopy(waves["Value"][M["wave"]])  # an Automatic wave with an enemy list
    wv = wave["Value"]

    # --- weapon class imports (copied from the game's own challenges that use weapons) ---
    c02 = load("TheDanceFloor_CHAL02_HardPoint.json"); c06 = load("TheDanceFloor_CHAL06_Ntarget.json")
    def find_import(asset, cls_name):
        for i, x in enumerate(asset["Imports"]):
            if x["ObjectName"] == cls_name and x["ClassName"] == "BlueprintGeneratedClass":
                return x, asset["Imports"][-x["OuterIndex"] - 1]
        return None, None
    weapon_idx = []
    for cls_name, pkg_path in WEAPONS:
        x, pk = find_import(c02, cls_name)
        if not x: x, pk = find_import(c06, cls_name)
        if not x and pkg_path:      # not used by any template challenge: clone the bottle's import pair with new names
            x, pk = find_import(c02, "BP_Throwable_Bottle_C")
            x = copy.deepcopy(x); pk = copy.deepcopy(pk)
            x["ObjectName"] = cls_name; pk["ObjectName"] = pkg_path
        if not x: raise SystemExit("weapon import not found: " + cls_name)
        ch["Imports"].append(copy.deepcopy(pk)); pidx = -len(ch["Imports"])
        cx = copy.deepcopy(x); cx["OuterIndex"] = pidx
        ch["Imports"].append(cx); weapon_idx.append(-len(ch["Imports"]))
        for n in (pk["ObjectName"], cls_name, "BlueprintGeneratedClass", "Package"):
            if n not in ch["NameMap"]: ch["NameMap"].append(n)
    # weapon entry template from CHAL02
    wtmpl = None
    for p in prop(c02["Exports"][1]["Data"], "m_RefillDescription")["Value"]:
        if p["Name"] != "m_Waves": continue
        for w in p["Value"]:
            for b in prop(w["Value"], "m_ArchetypesBuckets")["Value"]:
                wb = prop(b[1]["Value"], "m_WeaponBuckets")["Value"]
                if wb and not wtmpl: wtmpl = wb[0]
    for n in ("AIWeaponBucketDescription", "m_WeaponClass", "m_iWeaponNumber", "ObjectProperty", "IntProperty", "StructProperty"):
        if n not in ch["NameMap"]: ch["NameMap"].append(n)

    # bucket templates for types this map's waves don't list (all six exist in CHAL04's bank)
    newb = []
    for typ, count, maxc in ENEMIES:
        if typ not in btmpl:
            btmpl[typ] = copy.deepcopy(btmpl["Grunt"])      # not in this map's waves: the Grunt's entry under this type's name
            btmpl[typ][0]["Value"] = "EAIArchetype::" + typ
            add_name(ch, "EAIArchetype::" + typ)
        e = copy.deepcopy(btmpl[typ])
        bv = e[1]["Value"]
        prop(bv, "m_iNumberInBucket")["Value"] = count
        prop(bv, "m_iMaxInCombat")["Value"] = maxc
        wl = []
        for wi in weapon_idx:
            we = copy.deepcopy(wtmpl)
            prop(we["Value"], "m_WeaponClass")["Value"] = wi
            prop(we["Value"], "m_iWeaponNumber")["Value"] = WEAPON_NUMBER
            wl.append(we)
        prop(bv, "m_WeaponBuckets")["Value"] = wl
        fr = prop(bv, "m_iWeaponSpawnFrequency")["Value"]
        prop(fr, "LowerBound")["Value"][1]["Value"] = WEAPON_FREQUENCY[0]
        prop(fr, "UpperBound")["Value"][1]["Value"] = WEAPON_FREQUENCY[1]
        newb.append(e)
    # one bucket per borrowed boss slot for the stronger variants: off (0) until the Lua mod switches it on
    for slot in TIER_SLOTS:
        e = copy.deepcopy(next(x for x in newb if x[0]["Value"] == "EAIArchetype::Grunt"))
        e[0]["Value"] = "EAIArchetype::" + slot
        if e[0]["Value"] not in ch["NameMap"]: ch["NameMap"].append(e[0]["Value"])
        prop(e[1]["Value"], "m_iNumberInBucket")["Value"] = 0
        prop(e[1]["Value"], "m_iMaxInCombat")["Value"] = 0
        newb.append(e)
    prop(wv, "m_ArchetypesBuckets")["Value"] = newb
    rng = prop(wv, "m_iMinMaxInCombat")["Value"]
    prop(rng, "LowerBound")["Value"][1]["Value"] = MIN_MAX_IN_COMBAT[0]
    prop(rng, "UpperBound")["Value"][1]["Value"] = MIN_MAX_IN_COMBAT[1]
    if not OPENING_FIGHT:
        sit = prop(wv, "m_RelatedAISituation")["Value"]
        sit["AssetPath"]["PackageName"] = None
        sit["AssetPath"]["AssetName"] = "None"
        sit["SubPathString"] = None
    waves["Value"] = [wave]
    prop(ch["Exports"][2]["Data"], "m_iFinalWaveIndex")["Value"] = 0

    # --- own copy of the wave layout (a NEW map file; the original stays untouched) ---
    # CHAL04A's layout has a placed opening fight (BP_AiSituation_P, bSpawnAtBeginPlay = true) that spawns by itself,
    # independent of the wave. In the copy it's switched off. The lighting data (_BuiltData) stays the original's.
    if not OPENING_FIGHT:
        lay = open(os.path.join(J, LAYOUT + ".json"), encoding="utf-8").read()
        lay = lay.replace(LAYOUT + "_BuiltData", "\0BUILT\0").replace(LAYOUT, CUSTOM_LAYOUT).replace("\0BUILT\0", LAYOUT + "_BuiltData")
        lay = json.loads(lay)
        n = 0
        for e in lay["Exports"]:
            if e["ObjectName"] == M.get("start_fight"):
                for p in e.get("Data", []):
                    if p["Name"] == "bSpawnAtBeginPlay": p["Value"] = False; n += 1
            for part, (old, new) in M.get("script", {}).items():
                if "FunctionExport" in e["$type"] and part in e["ObjectName"]:
                    for st in e["ScriptBytecode"]:
                        if "LocalFinalFunction" in st["$type"] and st["Parameters"][0]["Value"] == old:
                            st["Parameters"][0]["Value"] = new; n += 1
                if "start_delay" in M and part == "ControlGiven" and e["ObjectName"].startswith("ExecuteUbergraph_"):
                    for st in e["ScriptBytecode"]:      # the wait step that continues at 15
                        if "CallMath" not in st["$type"] or len(st["Parameters"]) != 3: continue
                        secs, latent = st["Parameters"][1:]
                        if "StructConst" in latent["$type"] and latent["Value"][0]["Value"] == 15 and secs["Value"] == M["start_delay"][0]:
                            secs["Value"] = M["start_delay"][1]; n += 1
        if n != (len(M["script"]) + ("start_delay" in M) if "script" in M else 1): raise SystemExit("opening fight switch not found in the layout")

        # More wave spawners: a spawner (AAISpawner) holds ONE spawned enemy at a time, so the 12 spawners capped the fight at
        # about 12. Clone each one M['copies'] times (same spot): spawner actor + its RootComponent + its spawn-action object,
        # then add the clones to the level's actor list and the director's m_WaveSpawners.
        E = lay["Exports"]
        def lcls(e):
            ci = e["ClassIndex"]; return lay["Imports"][-ci - 1]["ObjectName"] if ci < 0 else E[ci - 1]["ObjectName"]
        level_i = next(i for i, e in enumerate(E) if "LevelExport" in e["$type"])
        director = next(e for e in E if lcls(e) == "BP_WaveRefillDirector_C")
        dlist = prop(director["Data"], "m_WaveSpawners")["Value"]
        if "spawners_from" in M: copy_spawners(load(M["spawners_from"] + ".json"), lay, level_i, dlist, CUSTOM_LAYOUT_PATH + "." + CUSTOM_LAYOUT)
        originals = [i + 1 for i, e in enumerate(E) if lcls(e) == "BP_AIWaveSpawner_C"]
        for nm in ("CLSpawner", "m_fSpawnDelay", "FloatProperty", "m_iArchetypesMask", "IntProperty"):
            if nm not in lay["NameMap"]: lay["NameMap"].append(nm)
        # let every wave spawner accept the borrowed boss slots (no m_iArchetypesMask in the file = the class default 126)
        mask_t = next(q for e in load("Arena_TheDanceFloor_CHAL04A.json")["Exports"] for q in (e.get("Data") or []) if q["Name"] == "m_iArchetypesMask")
        for s in originals:
            m = [q for q in E[s - 1]["Data"] if q["Name"] == "m_iArchetypesMask"]
            if not m:
                m = [copy.deepcopy(mask_t)]; m[0]["Value"] = 126
                E[s - 1]["Data"].insert(0, m[0])
            m[0]["Value"] |= TIER_MASK_BITS
        made = 0
        for c in range(M["copies"]):
            for s in originals:
                sp = E[s - 1]
                kids = [i + 1 for i, x in enumerate(E) if x["OuterIndex"] == s]
                new_s = len(E) + 1
                remap = {s: new_s}
                clones = []
                for k in kids:
                    kc = copy.deepcopy(E[k - 1]); kc["OuterIndex"] = new_s
                    kc["CreateBeforeCreateDependencies"] = [new_s if v == s else v for v in kc["CreateBeforeCreateDependencies"]]
                    clones.append(kc); remap[k] = new_s + len(clones)
                nsp = copy.deepcopy(sp)
                made += 1
                nsp["ObjectName"] = "CLSpawner_%d" % made
                txt = json.dumps(nsp["Data"])
                for p in nsp["Data"]:
                    if p["Name"] in ("m_RootComp", "RootComponent"): p["Value"] = remap[p["Value"]]
                    if p["Name"] == "m_SpawnAction":
                        for q in p["Value"]:
                            if q["Name"] == "m_Instance" and q["Value"] in remap: q["Value"] = remap[q["Value"]]
                # stagger the clones so copies of the same spot don't spawn together (user request): copy c waits (c+1) x SPAWN_STAGGER s
                nsp["Data"] = [p for p in nsp["Data"] if p["Name"] != "m_fSpawnDelay"]
                nsp["Data"].append({"$type": "UAssetAPI.PropertyTypes.Objects.FloatPropertyData, UAssetAPI", "Name": "m_fSpawnDelay",
                                    "ArrayIndex": 0, "PropertyGuid": None, "IsZero": False, "PropertyTagFlags": "None",
                                    "PropertyTypeName": None, "PropertyTagExtensions": "NoExtension", "Value": (c + 1) * SPAWN_STAGGER})
                for key in ("CreateBeforeSerializationDependencies", "SerializationBeforeSerializationDependencies"):
                    nsp[key] = [remap.get(v, v) for v in nsp[key]]
                E.append(nsp); E.extend(clones)
                lvl = E[level_i]
                lvl["Actors"].append(new_s); lvl["CreateBeforeSerializationDependencies"].append(new_s)
                entry = copy.deepcopy(dlist[0])
                entry["Name"] = str(len(dlist))
                entry["Value"]["SubPathString"] = "PersistentLevel." + nsp["ObjectName"]
                dlist.append(entry)
        print("layout: %d wave spawners (%d originals + %d clones)" % (len(dlist), len(originals), made))
        save(lay, CUSTOM_LAYOUT + ".json")
        # point the challenge (sublevel, director, player start) at the copy
        txt = json.dumps(ch).replace(LAYOUT, CUSTOM_LAYOUT)
        ch = json.loads(txt)
        for x in (CUSTOM_LAYOUT_PATH, CUSTOM_LAYOUT):
            if x not in ch["NameMap"]: ch["NameMap"].append(x)
        print("layout copy written: %s (opening fight off)" % CUSTOM_LAYOUT)

        # The main Dancefloor map lists its challenge layouts (LevelStreamingDynamic entries, one per layout); a challenge can only
        # activate a layout from that list. Add an entry for our copy: duplicate CHAL04A's entry and append it to the World's
        # raw StreamingLevels list (World export "Extras": int32 PersistentLevel, int32 count + ExtraReferencedObjects,
        # int32 count + StreamingLevels export indices).
        import base64, struct
        mm = load(MAIN_MAP + ".json")
        def mcls(e):
            ci = e["ClassIndex"]; return mm["Imports"][-ci - 1]["ObjectName"] if ci < 0 else mm["Exports"][ci - 1]["ObjectName"]
        old_full = LAYOUT_PATH + "." + LAYOUT
        src = next(i for i, e in enumerate(mm["Exports"]) if mcls(e) == "LevelStreamingDynamic"
                   and prop(e["Data"], "WorldAsset")["Value"]["AssetPath"]["AssetName"] == old_full)
        new = copy.deepcopy(mm["Exports"][src])
        used = {e["ObjectName"] for e in mm["Exports"]}
        k = 0
        while "LevelStreamingDynamic_%d" % k in used: k += 1
        new["ObjectName"] = "LevelStreamingDynamic_%d" % k
        prop(new["Data"], "WorldAsset")["Value"]["AssetPath"]["AssetName"] = CUSTOM_LAYOUT_PATH + "." + CUSTOM_LAYOUT
        mm["Exports"].append(new); new_idx = len(mm["Exports"])
        world_i = new["OuterIndex"] - 1
        world = mm["Exports"][world_i]
        if mcls(world) != "World": raise SystemExit("main map: entry's outer isn't the World")
        raw = base64.b64decode(world["Extras"])
        ints = list(struct.unpack("<%di" % (len(raw) // 4), raw))
        n_extra = ints[1]; pos = 2 + n_extra
        n_stream = ints[pos]
        if pos + 1 + n_stream != len(ints) or (src + 1) not in ints[pos + 1:]:
            raise SystemExit("main map: World data layout not as expected")
        ints[pos] = n_stream + 1; ints.append(new_idx)
        world["Extras"] = base64.b64encode(struct.pack("<%di" % len(ints), *ints)).decode()
        world["CreateBeforeSerializationDependencies"].append(new_idx)
        for x in (CUSTOM_LAYOUT_PATH, CUSTOM_LAYOUT_PATH + "." + CUSTOM_LAYOUT, new["ObjectName"]):
            if x not in mm["NameMap"]: mm["NameMap"].append(x)
        save(mm, MAIN_MAP + "_custom.json")
        print("main map: added streaming entry %s -> %s (World now lists %d sublevels)" % (new["ObjectName"], CUSTOM_LAYOUT, n_stream + 1))
    BANK_ORIG, BANK_NAME = M["bank"], M["custom_bank"]
    bk = open(os.path.join(J, M["bank_json"] + ".json"), encoding="utf-8").read().replace(M["bank_src"], BANK_NAME)
    if "bank_src_dir" in M: bk = bk.replace(*M["bank_src_dir"])
    bk = json.loads(bk)
    be = bk["Exports"][0]
    tidx = add_import(bk, M["bank_parent"], BANK_DIR + TIER_BANK, TIER_BANK)
    plist = prop(be["Data"], "ParentTables")["Value"]
    pe = copy.deepcopy(plist[0]); pe["Name"] = str(len(plist)); pe["Value"] = tidx
    plist.append(pe)
    be["SerializationBeforeSerializationDependencies"].append(tidx)
    save(bk, BANK_NAME + ".json")
    ch = json.loads(json.dumps(ch).replace(BANK_ORIG, BANK_NAME))
    print("bank %s has %d parent tables (rows for bosses / Adv / mini-bosses: %d)" % (BANK_NAME, len(plist), len(tier_rows)))

    # Keep the tier table loaded from the menu on: the game loads a fresh bank at every (re)start, rebuilt from its parent tables, and picks
    # its characters before Lua can edit it. So the challenge class (loaded in the menus and during runs) gets a variable that points
    # at our tier table; Lua edits the slots there, and every fresh bank copies them.
    eng = [i for i, x in enumerate(ch["Imports"]) if x["ObjectName"] == "/Script/Engine" and x["ClassName"] == "Package"]
    eng = -eng[0] - 1 if eng else raw_import(ch, "/Script/CoreUObject", "Package", "/Script/Engine", 0)
    dt_cls = raw_import(ch, "/Script/CoreUObject", "Class", "DataTable", eng)
    t_pkg = raw_import(ch, "/Script/CoreUObject", "Package", BANK_DIR + TIER_BANK, 0)
    t_obj = raw_import(ch, "/Script/Engine", "DataTable", TIER_BANK, t_pkg)
    add_name(ch, "m_CLTierTable", "ObjectProperty")
    ce, de = ch["Exports"][0], ch["Exports"][1]
    if "ClassExport" not in ce["$type"] or not de["ObjectName"].startswith("Default__"): raise SystemExit("challenge exports not as expected")
    ce["LoadedProperties"].append({"$type": "UAssetAPI.FieldTypes.FObjectProperty, UAssetAPI", "PropertyClass": dt_cls, "ArrayDim": "TArray",
        "ElementSize": 8, "PropertyFlags": "CPF_Edit, CPF_BlueprintVisible, CPF_DisableEditOnInstance", "RepIndex": 0, "RepNotifyFunc": "None",
        "BlueprintReplicationCondition": "COND_None", "RawValue": None, "SerializedType": "ObjectProperty", "Name": "m_CLTierTable",
        "Flags": "RF_Public", "MetaDataMap": None})
    ce["CreateBeforeSerializationDependencies"].append(dt_cls)
    de["Data"].append({"$type": "UAssetAPI.PropertyTypes.Objects.ObjectPropertyData, UAssetAPI", "Name": "m_CLTierTable", "ArrayIndex": 0,
        "PropertyGuid": None, "IsZero": False, "PropertyTagFlags": "None", "PropertyTypeName": None, "PropertyTagExtensions": "NoExtension",
        "Value": t_obj})
    de["CreateBeforeSerializationDependencies"].append(t_obj)
    # the club's challenge (the one in the menu) also points at the other maps' challenge classes, so they're loaded with it
    if M is MAPS[0]:
        core = [i for i, x in enumerate(ch["Imports"]) if x["ObjectName"] == "/Script/CoreUObject" and x["ClassName"] == "Package"]
        core = -core[0] - 1 if core else raw_import(ch, "/Script/CoreUObject", "Package", "/Script/CoreUObject", 0)
        obj_cls = raw_import(ch, "/Script/CoreUObject", "Class", "Object", core)
        ce["CreateBeforeSerializationDependencies"].append(obj_cls)
        for other in MAPS[1:]:
            var, name = "m_CLMap" + other["name"].capitalize(), other["challenge"]
            m_pkg = raw_import(ch, "/Script/CoreUObject", "Package", "/Game/Blueprints/Arena/Challenges/Custom/" + name, 0)
            m_cls = raw_import(ch, "/Script/Engine", "BlueprintGeneratedClass", name + "_C", m_pkg)
            add_name(ch, var)
            f = copy.deepcopy(ce["LoadedProperties"][-1]); f["Name"] = var; f["PropertyClass"] = obj_cls; ce["LoadedProperties"].append(f)
            q = copy.deepcopy(de["Data"][-1]); q["Name"] = var; q["Value"] = m_cls; de["Data"].append(q)
            de["CreateBeforeSerializationDependencies"].append(m_cls)
    save(ch, CHALLENGE + ".json")
    print("challenge json written (template %s): %s" % (TEMPLATE, ENEMIES))

for M in MAPS: build_map(M)

# ======================= 2. settings (host slot) =======================
st = load("BP_ArenaSettings_m.json")
imps = st["Imports"]
ci = next(i for i, x in enumerate(imps) if x["ObjectName"] == "TheRain_CHAL01_Wave_C")   # template import pair
pi = -imps[ci]["OuterIndex"] - 1
batches = prop(st["Exports"][1]["Data"], "m_ArenaBatches")
card = next(b for b in batches["Value"] if prop(b["Value"], "m_IdentifierTag")["Value"][0]["Value"] == CARD_TAG)
lst = prop(card["Value"], "m_ChallengesList")
pkg = copy.deepcopy(imps[pi]); pkg["ObjectName"] = "/Game/Blueprints/Arena/Challenges/Custom/" + MAPS[0]["challenge"]
imps.append(pkg); pkg_idx = -len(imps)
cls = copy.deepcopy(imps[ci]); cls["ObjectName"] = MAPS[0]["challenge"] + "_C"; cls["OuterIndex"] = pkg_idx
imps.append(cls); cls_idx = -len(imps)
for n in (pkg["ObjectName"], cls["ObjectName"]):
    if n not in st["NameMap"]: st["NameMap"].append(n)
replaced = imps[-lst["Value"][CARD_SLOT]["Value"] - 1]["ObjectName"]
lst["Value"][CARD_SLOT]["Value"] = cls_idx
print("settings: card %s slot %d: %s -> %s" % (CARD_TAG, CARD_SLOT + 1, replaced, cls["ObjectName"]))
save(st, "BP_ArenaSettings_custom.json")
