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
TITLE = "Custom Level"
DESC  = "Endless waves on the Dancefloor (InfiniteArena mod)."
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
    ("SuperGrunt",    0, 0),    # 2026-12-04: Grunt that SPAWNS as the buffed "Last Man" (see SUPER_* below)
]
# Super Grunt (user request 2026-12-04): the arena Grunt's scenario normally starts as a normal Grunt and switches to the buffed
# "Last Man" (BP_Grunt_LastManDB_Arena: health 300 / structure 450 vs 220 / 330, miniboss moves) after a nearby takedown.
# Our copy of that scenario STARTS in the Last Man phase. Waves count enemies per EAIArchetype and all Grunts share one, so the
# Super Grunt borrows an unused boss slot (SUPER_SLOT) whose bank row spawns Grunt characters with the Super scenario.
SUPER_SLOT = "Yang"                 # EAIArchetype value borrowed for the Super Grunt (11). If boss-only behaviour shows, try another
SUPER_SCEN = "Grunt_Scenario_ArenaSuper"           # new scenario asset (same folder as the game's Grunt arena scenarios)
SUPER_SCEN_PATH = "/Game/DB/AI/Archetypes/Grunt/_Arena/Generic/" + SUPER_SCEN
SUPER_SRC_ROW = "H2_Club_Grunt"     # bank row whose characters the Super Grunt uses
BANK_ORIG = "ArchetypeBank_TheDancefloor_CHAL04"
BANK_NAME = "ArchetypeBank_TheDancefloor_CustomLevel"  # our own copy of the bank (same folder), + the Super Grunt row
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
TEMPLATE = "TheDanceFloor_CHAL04A_HardPoint"
LAYOUT        = "Arena_TheDanceFloor_CHAL04A"        # the template's wave layout (sublevel map)
CUSTOM_LAYOUT = "Arena_TheDanceFloor_CustomLevel"    # our copy (same folder), used when OPENING_FIGHT = False
CUSTOM_LAYOUT_PATH = "/Game/Maps/TU_3/H2_Arenas/DanceFloor/LD/Challenges/" + CUSTOM_LAYOUT
LAYOUT_PATH   = "/Game/Maps/TU_3/H2_Arenas/DanceFloor/LD/Challenges/" + LAYOUT
SPAWN_STAGGER = 0.75                                 # seconds: clone c of a spawner has m_fSpawnDelay (c+1) x this
SPAWNER_COPIES = 4                                  # extra copies of each of the layout's 12 wave spawners (12 x 5 = 60 spawn slots)
MAIN_MAP      = "Arena_Dancefloor_Main"              # the Dancefloor persistent map; lists the layouts it can stream in
CARD_TAG  = "Arena.Batch.16"        # host card: first Dragon card (0 stars). NOT Batch.24 (Red Room, the user's favourite)
CARD_SLOT = 0                       # which of its 5 slots (0 = first) is replaced
# ---------------------------------------------------------

def load(n): return json.load(open(os.path.join(J, n), encoding="utf-8"))
def save(o, n): json.dump(o, open(os.path.join(J, n), "w", encoding="utf-8"), indent=1)
def prop(lst, name): return next(p for p in lst if p["Name"] == name)

def set_text(p, key, s):
    p.update({"HistoryType": "Base", "TableId": None, "Namespace": "InfiniteArena",
              "CultureInvariantString": s, "Value": key})

# ======================= 1. challenge =======================
txt = open(os.path.join(J, TEMPLATE + ".json"), encoding="utf-8").read()
txt = txt.replace("H2_TheDanceFloor/" + TEMPLATE, "Custom/CustomLevel_Wave").replace(TEMPLATE, "CustomLevel_Wave")
ch = json.loads(txt)
for n in ("InfiniteArena", "Title", "Desc"):
    if n not in ch["NameMap"]: ch["NameMap"].append(n)

cdo = ch["Exports"][1]["Data"]
set_text(prop(cdo, "m_Title"), "Title", TITLE)
set_text(prop(cdo, "m_Description"), "Desc", DESC)
ch["Exports"][1]["Data"] = cdo = [p for p in cdo if p["Name"] not in ("m_bOverrideOutfit", "m_iOutfitIndex")]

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
wave = copy.deepcopy(waves["Value"][0])          # first wave: Automatic, has the opening placed fight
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
    src_typ = "Grunt" if typ == "SuperGrunt" else typ
    if src_typ not in btmpl:
        raise SystemExit("enemy type %s is not in this map's waves (available: %s)" % (typ, ", ".join(btmpl)))
    e = copy.deepcopy(btmpl[src_typ])
    if typ == "SuperGrunt":
        e[0]["Value"] = "EAIArchetype::" + SUPER_SLOT
        if e[0]["Value"] not in ch["NameMap"]: ch["NameMap"].append(e[0]["Value"])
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
        if e["ObjectName"] == "BP_AiSituation_P":
            for p in e.get("Data", []):
                if p["Name"] == "bSpawnAtBeginPlay": p["Value"] = False; n += 1
    if n != 1: raise SystemExit("opening fight switch not found in the layout")

    # More wave spawners: a spawner (AAISpawner) holds ONE spawned enemy at a time, so the 12 spawners capped the fight at
    # about 12. Clone each one SPAWNER_COPIES times (same spot): spawner actor + its RootComponent + its spawn-action object,
    # then add the clones to the level's actor list and the director's m_WaveSpawners.
    E = lay["Exports"]
    def lcls(e):
        ci = e["ClassIndex"]; return lay["Imports"][-ci - 1]["ObjectName"] if ci < 0 else E[ci - 1]["ObjectName"]
    level_i = next(i for i, e in enumerate(E) if "LevelExport" in e["$type"])
    director = next(e for e in E if lcls(e) == "BP_WaveRefillDirector_C")
    dlist = prop(director["Data"], "m_WaveSpawners")["Value"]
    originals = [i + 1 for i, e in enumerate(E) if lcls(e) == "BP_AIWaveSpawner_C"]
    for nm in ("CLSpawner", "m_fSpawnDelay", "FloatProperty"):
        if nm not in lay["NameMap"]: lay["NameMap"].append(nm)
    made = 0
    for c in range(SPAWNER_COPIES):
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
    print("layout: %d wave spawners (12 originals + %d clones)" % (len(dlist), made))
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
# --- Super Grunt: own scenario (starts as the Last Man) + own bank copy with a row for it ---
def walk_set(o, name, old, new):
    n = 0
    if isinstance(o, dict):
        if o.get("Name") == name and o.get("Value") == old: o["Value"] = new; n += 1
        for v in o.values(): n += walk_set(v, name, old, new)
    elif isinstance(o, list):
        for v in o: n += walk_set(v, name, old, new)
    return n
sc = json.loads(open(os.path.join(J, "Grunt_Scenario_ArenaAdv.json"), encoding="utf-8").read()
                .replace("Grunt_Scenario_ArenaAdv", SUPER_SCEN))
lm = next(-i - 1 for i, x in enumerate(sc["Imports"])
          if x["ObjectName"] == "BP_Grunt_LastManDB_Arena_C" and x["ClassName"] == "BlueprintGeneratedClass")
sd = sc["Exports"][0]["Data"]
prop(sd, "m_rootPhase")["Value"] = lm
n0 = prop(sd, "m_PhaseNodes")["Value"][0]["Value"]
prop(n0, "m_PhaseArchetype")["Value"] = lm
prop(n0, "m_WeakerPhaseArchetype")["Value"] = 0
prop(n0, "m_StrongerPhaseArchetype")["Value"] = 0
# already the Last Man: no takedown switch. (A plain [] breaks UAssetGUI's fromjson; copy the Last Man node's own empty list.)
n1 = prop(sd, "m_PhaseNodes")["Value"][1]["Value"]
n0[n0.index(prop(n0, "m_PhaseTransitions"))] = copy.deepcopy(prop(n1, "m_PhaseTransitions"))
save(sc, SUPER_SCEN + ".json")

bk = json.loads(open(os.path.join(J, "ArchetypeBank_CHAL04.json"), encoding="utf-8").read().replace(BANK_ORIG, BANK_NAME))
bi = bk["Imports"]
gi = next(i for i, x in enumerate(bi) if x["ObjectName"] == "Grunt_Scenario_ArenaBase" and x["ClassName"] == "AIPhaseScenario")
pk = copy.deepcopy(bi[-bi[gi]["OuterIndex"] - 1]); pk["ObjectName"] = SUPER_SCEN_PATH
bi.append(pk); pidx = -len(bi)
sx = copy.deepcopy(bi[gi]); sx["ObjectName"] = SUPER_SCEN; sx["OuterIndex"] = pidx
bi.append(sx); sidx = -len(bi)
rows = bk["Exports"][0]["Table"]["Data"]
row = copy.deepcopy(next(r for r in rows if r["Name"] == SUPER_SRC_ROW))
row["Name"] = "CL_SuperGrunt"
prop(row["Value"], "m_eAIArchetype")["Value"] = "EAIArchetype::" + SUPER_SLOT
if walk_set(row, "m_PhaseScenarios", -gi - 1, sidx) == 0: raise SystemExit("Super Grunt: no scenario reference in the source row")
rows.append(row)
for x in (SUPER_SCEN_PATH, SUPER_SCEN, "CL_SuperGrunt", "EAIArchetype::" + SUPER_SLOT):
    if x not in bk["NameMap"]: bk["NameMap"].append(x)
save(bk, BANK_NAME + ".json")
ch = json.loads(json.dumps(ch).replace(BANK_ORIG, BANK_NAME))
print("super grunt: scenario %s (starts as Last Man), bank %s + row CL_SuperGrunt (slot %s)" % (SUPER_SCEN, BANK_NAME, SUPER_SLOT))

save(ch, "CustomLevel_Wave.json")
print("challenge json written (template %s): %s" % (TEMPLATE, ENEMIES))

# ======================= 2. settings (host slot) =======================
st = load("BP_ArenaSettings_m.json")
imps = st["Imports"]
ci = next(i for i, x in enumerate(imps) if x["ObjectName"] == "TheRain_CHAL01_Wave_C")   # template import pair
pi = -imps[ci]["OuterIndex"] - 1
pkg = copy.deepcopy(imps[pi]); pkg["ObjectName"] = "/Game/Blueprints/Arena/Challenges/Custom/CustomLevel_Wave"
imps.append(pkg); pkg_idx = -len(imps)
cls = copy.deepcopy(imps[ci]); cls["ObjectName"] = "CustomLevel_Wave_C"; cls["OuterIndex"] = pkg_idx
imps.append(cls); cls_idx = -len(imps)
for n in ("/Game/Blueprints/Arena/Challenges/Custom/CustomLevel_Wave", "CustomLevel_Wave_C"):
    if n not in st["NameMap"]: st["NameMap"].append(n)

batches = prop(st["Exports"][1]["Data"], "m_ArenaBatches")
card = next(b for b in batches["Value"] if prop(b["Value"], "m_IdentifierTag")["Value"][0]["Value"] == CARD_TAG)
lst = prop(card["Value"], "m_ChallengesList")
replaced = imps[-lst["Value"][CARD_SLOT]["Value"] - 1]["ObjectName"]
lst["Value"][CARD_SLOT]["Value"] = cls_idx
save(st, "BP_ArenaSettings_custom.json")
print("settings json written: card %s slot %d: %s -> CustomLevel_Wave_C" % (CARD_TAG, CARD_SLOT + 1, replaced))
