# How Sifu is built: research notes (2026-11-26)

Sources: our UE4SS class dump (`Win64\ue4ss\CXXHeaderDump\`), the game's pak file header, the
[Sifu Modding Wiki](https://sifu-modding.gitbook.io/sifu-modding-wiki), and the open-source UE4SS mod
[TailCoop](https://github.com/mashburnn/tailcoop) (a co-op mod that hooks Sifu's arena waves and spawns enemies).

## 1. Engine and files
- Unreal Engine 4.26.2. All game content is in ONE pak: `Sifu\Content\Paks\pakchunk0-WindowsNoEditor.pak` (31 GB) + `.sig`.
- Pak version 11, **index AES (Advanced Encryption Standard) encrypted**. The community wiki publishes the key on its
  [Information page](https://sifu-modding.gitbook.io/sifu-modding-wiki/modding-sifu/information).
- **Pak mods are the community standard**: put `MyMod.pak` + `MyMod.sig` in `Sifu\Content\Paks\~mods\` (a new folder = only
  adding files). The wiki's UnrealPak scripts create the `.sig` for you. Mod 1040 ("unlock every arena") and most Nexus mods work this way.
- Tools the community uses: FModel (browse/export the pak), UAssetGUI (edit .uasset data), UnrealPak (pack), Unreal Editor 4.26.2
  (only for new Blueprints, models or maps).

## 2. How the arena menu is built (from the class dump)
- `USCGameSettings.m_ArenaSettings` -> soft class pointer to **`BP_ArenaSettings_C`** (a Blueprint subclass of `UArenaSettings`).
  **Its class default object holds the real card list.** The C++ `Default__ArenaSettings` is empty (our probe read that one: 0 cards).
- `UArenaSettings.m_ArenaBatches` = TArray of `FArenaBatch`, **one per card** in the Arenas row:
  `m_ChallengesList` (challenge classes), `m_Name` (FText), `m_IdentifierTag` (gameplay tag), `m_ContentRestrictionTag`,
  `m_iStarsCountToUnlock`, `m_BatchFilters`.
- Menu widget `BP_Menu_ArenaSelection_C`: copies the list into its own `ArenaBatchesData` (via `ArenaManagerBlueprintHelper:
  BPF_GetArenaBatches(restrictionTag, filterTag)`), builds one `BP_Arena_Batch_Animated_C` card widget per batch
  (`InitArenaBatchWidgets`, `FillDataInArenaBatchWidgets`), and travels with `TravelToArena`.
- **Card picture:** `BP_BatchUI_Settings_C.TexturesByBatch` (TMap gameplay tag -> Default/Selected texture). A new card with a
  new tag has no picture unless this map gets an entry too. `TagToArena` (tag -> `BP_ArenasIndex_Enum`, 15 slots) maps tags to arena locations.
- **Challenges inside a card** = `UArenaChallengeDescription` classes (wave data, objective). The save keeps progress per
  challenge NAME (`FProfileData.m_aArenaSavePerChallenge`), so new challenges get their own save entry.
- Built-in **Custom Mode** ("CUSTOM ON", Alt): `BPF_EnableArenaCustomMode`; settings saved as `m_ArenaCustomCheats`
  (tag -> string) in the profile. These are the official modifiers (not wave composition).
- Some Blueprints are **nativized** (compiled to C++; names like `bpp__X__pf`), e.g. `BPFL_ArenaMenuHelpers`. These can't be
  replaced by a pak Blueprint edit, but the data assets (settings, challenges) can.

## 3. Lessons from TailCoop (a UE4SS Lua mod that works in Sifu arenas)
- Built on **UE4SS v3.0.1 Beta** (we use v4.0.0). It needs `HookLoadMap`, `HookAActorTick`, `HookGameViewportClientTick`,
  `HookProcessConsoleExec` = 0 in `UE4SS-settings.ini` (we only set HookLoadMap).
- It **registers hooks in a retry loop** (every 1 s until the Blueprint class is loaded). Our one-time `RegisterHook` at startup
  can silently miss Blueprint functions. That may explain why our `BPE_*` and `ReceiveDrawHUD` hooks "never fired".
- **Spawning enemies works**: it repurposes level `AISpawner` actors (`BPF_SetSpawningClass` -> `BPF_WantsSpawn` ->
  `BPF_GetSpawnedAI`), or falls back to `BeginDeferredActorSpawnFromClass` + `FinishSpawningActor`. Archetypes via
  `StaticFindObject(path)`. Enemies are found with `FindAllOf("FightingCharacter")` (`m_AIComponent.m_Spawner` contains "WaveSpawner").
- It reads UObject return values (`BPF_GetSpawnedAI`), which come back INVALID for us. **UE4SS v4.0.0 may be the cause** (an unconfirmed theory).
- **Our own tests (2026-12-19): the repurposed-spawner way did NOT spawn anything for us** on UE4SS v4.0.0 (CLAUDE.md section 12b). What works:
  adding enemies to the wave through our own parent table in the pak.
- A Nexus enemy-spawner mod (264) spawns **bosses with their arena archetypes** (multiple phases), so bosses in arenas are possible.

## 4. What this means for our goals
| Goal | Best route |
|---|---|
| Own "Custom Level" card in the Arenas row | **Pak data mod**: edit `BP_ArenaSettings` (add a batch) + `BP_BatchUI_Settings` (picture) + add a new challenge asset. Lua appending at runtime is fragile (menu caches, widget count). |
| Custom wave (types, counts, max at once) | Our Lua edits of challenge data (proven) or a challenge asset in the pak. |
| Endless / fixed count / no timer | Lua (proven for endless). |
| Stronger enemies (Adv / mini-boss) | Done in v1.3.0: own enemy table in the pak + boss slots 7-11 (CLAUDE.md section 12b). |
| Bosses | Try the same table (untested). Spawning via `AISpawner` like TailCoop / mod 264 failed in our tests. |
| Live testing | Lua stays the dev loop. Pak changes need a game restart. |

## 5. Open questions (answers 2026-11-26)
- Where `BP_ArenaSettings` lives: **`/Game/Blueprints/Arena/BP_ArenaSettings`** (found with repak + the wiki key).
- Does a `~mods` pak with a copied `.sig` load on the Epic build 6770? **Yes** (verified in-game).
- Can the menu show a new card? **No**: 24 card widgets x 5 slots are fixed in the menu design. A mod must replace a slot.
- Would UE4SS v3.0.1 fix the invalid-return-value problem? Still untested.
- Dancefloor challenges are mostly capture-point / kill-target ones; CHAL04A, CHAL06 and CHAL07 are real wave challenges (Custom Level is
  built on CHAL04A). Its CHAL01 has a native infinite wave "INF" (counts -1).
