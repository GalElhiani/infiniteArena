# Sifu "Custom Level" mod (InfiniteArena)

A UE4SS (Unreal Engine 4 Scripting System) Lua mod for **Sifu** (Epic Games version, Unreal Engine 4.26.2)
that adds a **fully customizable "Custom Level" mode** built on the game's own arena maps.

> **New here?** This file = the **what and why** (goal, status, roadmap).
> [`CLAUDE.md`](CLAUDE.md) = the **verified technical details** (paths, classes, the dev loop, what works and
> what does NOT). Read both before changing anything, and don't re-research what CLAUDE.md marks as verified.
> Last updated: 2026-12-24. **Current release: v1.3.1** (pak: GitHub Releases page; local snapshots in the `releases` folder).

> ℹ️ **Currently ENABLED** (2026-12-19): the UE4SS Lua mod + the **Custom Level pak mod**. See "Turning the mod on and off" below.

---

## Turning the mod on and off
All in `C:\Program Files\Epic Games\Sifu\Sifu\Binaries\Win64\`. Reversible, and no game files are touched.

| Goal | Do this |
|---|---|
| **Everything off** (normal Sifu, no UE4SS windows) | rename `dwmapi.dll` -> `dwmapi.dll.disabled` |
| **Everything on** (for modding / testing) | rename `dwmapi.dll.disabled` -> `dwmapi.dll` |
| Only the mod off (UE4SS still loads) | rename `ue4ss\Mods\InfiniteArena\enabled.txt` -> `enabled.txt.off` |
| **Custom Level card off** (pak mod) | delete `Sifu\Content\Paks\~mods\` (the game must be closed) |
| Uninstall completely | delete `dwmapi.dll` (or `dwmapi.dll.disabled`) and the `ue4ss\` folder |

The game must be closed when renaming.

---

## End goal

A "Custom Level" option where the player can:

| Setting | Options |
|---|---|
| **Map** | any existing arena location (wanted first: the **Dancefloor / club**) |
| **Enemy count** | a fixed number, or **infinite** (enemies keep refilling) |
| **Enemy types** | any mix of Servant, Grunt, Flashkick, BigGuy, Bodyguard, Firedisciple, with a count each |
| **Max attacking at once** | how many enemies fight the player at the same time |
| **Bosses** *(stretch goal)* | Fajar, Sean, Kuroki, Jinfeng (`Fengjie` in the game's data), Yang |
| **Timer** | none (no round time limit) |
| **Menu entry** | "Custom Level" as its own choice in the game's arena menu |
| **Feedback** | the player can see that the mod is active and working |
| **Dev workflow** | change code and config while the game runs, no restarts |
| **Later** | difficulty that ramps up over time, in-game hotkeys, an in-game UI to build the level |

### Ground rules (from the user)
- **No new geometry.** Reuse existing arena maps so the navmesh (the AI's walkable-area map) and AI behaviour stay intact.
- **Only add files.** Never modify or delete original game files. Uninstall = delete `Win64\dwmapi.dll` and `Win64\ue4ss\`.
- **Ask before downloading or installing anything** (official GitHub releases only).
- Short steps, one issue at a time, and every abbreviation written out in parentheses.

---

## How it works (core idea)

Every arena challenge has a **challenge description** object holding its wave list. Each wave has an
**enemy-type list** (type -> count and max-at-once). The mod rewrites that data so the arena spawns what the player configured.

Three verified facts drive the design:
1. **The game reads wave data only when a run starts.** So the mod edits the chosen arena **in the menus, before the run**.
2. **The round ends when the objective reaches its final wave index.** The mod raises it so the round never ends.
3. Some waves are **"placed" fights** with no enemy-type list (enemies from fixed spawn points). Only waves WITH a list can be customized.

**Custom Level** (the pak's own challenge) gets its wave data from the settings window. The older way, for a normal arena named in
`config.lua` (`Arena`, empty by default): its last wave with an enemy-type list gets 9999 enemies per type, so the round refills endlessly.
In The Rain, challenge 1, round 3 never ends (100+ kills tested), **from the first run**.

---

## Current status

| Feature | Status |
|---|---|
| UE4SS installed and running (with the `HookLoadMap = 0` crash fix) | ✅ done |
| Class dump and research of arena, wave and spawner classes | ✅ done |
| Round never ends | ✅ works |
| Endless round (edit wave data) | ✅ works **on the first run**: `Arena` in `config.lua` is edited in the menus before the run |
| Kill counter | ✅ works |
| Live reload (no game restarts) | ✅ works: saving `main.lua` reloads the mod, `config.lua` is re-read every 2 s, originals saved to `originals.lua` |
| Debug overlay (external window over the game) | ✅ works: `tools\overlay.bat`, green "InfiniteArena Active" + kills / endless round / "ready" |
| In-game UI | ❌ all in-game attempts failed (see CLAUDE.md section 6), switched off |
| Timer freeze | ⚠️ written, untested (the test arena has no timer) |
| Pak mods load (`~mods` + copied `.sig`) | ✅ verified |
| "Custom Level" in the Arenas menu | ✅ shows: Dragon row, first card, first slot (replaces Hangar challenge 6) |
| Custom Level runs on the Dancefloor | ✅ the map loads |
| Custom Level enemies keep spawning (endless) | ✅ works |
| No opening fight in Custom Level | ✅ works (own layout copy + an entry in the main Dancefloor map) |
| Settings window (`Mods\InfiniteArena\tools\customlevel.bat`, F6, or auto-open on the slot) with Apply | ✅ works, also during a run (used at the next start/restart) |
| Enemy count (number or infinite), fighting at once (number), enemy mix (% sliders or exact numbers) | ✅ works |
| Stronger enemies: Adv + mini-boss versions of every type except the Servant (v1.3.0) | ✅ works (tested with exact numbers + Infinite; percentages and fixed counts with stronger enemies not tested in game yet) |
| The fight stays full: a beaten enemy is replaced right away (v1.3.1; before, new ones only came when fewer than "at once" minus 2 were left) | ✅ works |
| Weapons on/off + weapon mix (incl. knife (kodachi) + machete), each enemy type only gets the weapons it uses in the game | ✅ works |
| Up to about 60 enemies in the fight (60 spawn points, staggered 0.75 s) | ✅ works. Above about 12, many wait idle (Sifu AI design, accepted) |
| Keep dead enemies (bodies stay) | ✅ works (v1.2.0): the lying body copies (impostors) no longer fade out. No ghosts |
| Settings window on Linux (`customlevel_linux.py`, Steam / Proton) | ✅ included since December 2026 (setup: INSTALLATION_GUIDE.md); the v1.3.0 version isn't tested in game on Linux yet |
| Choose the map (Phase 4) | 📝 planned, see roadmap |
| Randomizer checkbox (Phase 3c) | 📝 planned, see roadmap |
| Scoring: style points + survival time + kills (Phase 3d) | ⏸️ on hold until there's a finished product. So far: game's own HUD timer ✅ (`m_bUseChrono`), overlay time + kills built (untested on screen), style score still 0 |
| Bosses | ❌ not researched |
| Real in-game UI (Blueprint widget mod) | 🔬 to research |

---

## Roadmap

### ✅ Phase 0: Live development loop. Done.
Auto-reload on save, live config watching, persistent originals. See CLAUDE.md section 4.

### ✅ Phase 0b: Feedback. Done as an external debug overlay.
In-game options failed (UE4SS quirks on Sifu). The external overlay shows the mod's heartbeat. The real in-game UI is Phase 6.

### ✅ Phase 1: Edit before the run starts. Done.
`config.lua`: `Arena = "H3_TheRain/TheRain_CHAL01_Wave"`. The mod finds that challenge in the menus and edits it.

### ✅ Phase 2: Custom Level card (pak mod). Done (v1.0.0).
Why a pak: no Dancefloor challenge could be turned into an endless wave fight by Lua alone. The pak adds a real wave challenge
on the Dancefloor and puts it in the Arenas menu.
- ✅ Tools (FModel, UAssetGUI, repak), reading the game pak, decoding the arena data, and a one-command rebuild (`work/build.sh`).
- ✅ The menu has exactly 24 cards x 5 slots (no new cards possible). Custom Level **replaces slot 1 of the first Dragon card**.
  The Red Room card (the last Dragon card) stays untouched, because the user likes it.
- ✅ Endless enemies (built on CHAL04A, which despite its name is a real wave layout), and no opening fight (own layout copy).

### ✅ Phase 3: Customization. Done (v1.0.0 -> v1.3.0).
- ✅ Settings window `Mods\InfiniteArena\tools\customlevel.bat` (or F6 in game, or it auto-opens on the Custom Level slot), with Apply. It works during a run
  (used at the next start / restart).
- ✅ Enemy count (number or infinite), fighting at once (number, 1+), enemy mix (slider per type, %).
- ✅ Weapons on/off + weapon mix (bottle, wooden stick, wooden bat, bo staff, metal bat, knife (kodachi), machete). Each enemy type only
  gets the weapons it uses in the game (bo staff = Firedisciples only, knife = Grunts only; 2026-12-17).
- ✅ Up to about 60 enemies in the fight (60 spawn points; the pool cap is raised automatically).
- ✅ Enemy mix as percentages or exact numbers (a button switches), v1.3.0.
- ✅ Stronger enemies, v1.3.0: per type (not the Servant) how many are regular, Adv and mini-boss. At most 5 stronger kinds at once.
  Needs the v1.3.0 pak. The game's "Stronger enemies" modifier seems to move every enemy up one step (regular -> Adv -> mini-boss), so
  with it on, Adv and mini-boss enemies come out the same. How it works: CLAUDE.md section 12b.
- ✅ "Keep dead enemies" checkbox (bodies stay), v1.2.0. How it works: CLAUDE.md section 14.
- Known, accepted: above about 12 enemies, many just wait (Sifu's AI only lets a few engage at once; even the "Unlimited threats"
  modifier only allows 3). About 8-12 looks normal. Making more of them engage = a possible later research item.

### Phase 3c: Randomizer checkbox *(planned, small)*
A tick box in the settings window: **"Randomize enemies"**. When on, the enemies that come are random instead of following the
enemy-mix sliders.
- Simplest version (Lua only): before each run and every so often during it, the mod picks a random mix of the 6 normal types
  (and, with weapons on, a random weapon mix) and writes it into the wave, the same way the sliders do now.
- To decide with the user: random per run vs. changing during the run; whether random includes every type or only the ones whose
  slider is above 0 (sliders as the "allowed" list); whether weapons are randomized too.
- Limit: the game reads the wave data when a run starts (verified), so a change mid-run may only show at the next start/restart.
  Live mid-run variety would need a different trick (to research).
- **Done when:** with the box ticked, two runs in a row clearly bring different enemy types, and unticking returns to the slider mix.

### ⏸️ Phase 3d: Scoring + medals *(ON HOLD until there's a finished product; user's design 2026-11-28)*
Three numbers shown side by side (option A, no combined total): **Style points**, **Survival time**, **Kills**.
- **Style points** = the XP the game itself gives for fighting well (hits, perfect links, guard breaks, dodges, parries, avoids,
  absorbs, killing blows, per-enemy bonus: `UCharacterProgressionDB` / `UStatsDB`), counted from the run's start. Same feel as the
  campaign. Source to verify: `UStatsComponent:BPF_GetGlobalXP()` on the player (a number return, which works in this UE4SS build).
- **Survival time** = a timer counting up from the run's start.
- **Kills** = the mod's existing kill counter (`OnAIDownDetected` hook).
- **The run ends when the player runs out of lives** (Sifu's age/death system), not at the first death. Then the final numbers freeze.
- Shown live in the external overlay; best scores (per settings setup, since 60 enemies is a different game than 5) + the last run
  in the settings window, saved to a file.
- Research first: (1) does XP grow during an arena run, and where to read it; (2) how to detect "out of lives" from the player's
  health component (`m_eDownState` / `m_iLifeStock`).
- **Done when:** a full run shows live style / time / kills, they freeze when the last life is gone, and the best scores are kept.
- Progress 2026-11-28:
  - ✅ **Game's own HUD timer** in Custom Level (the mod sets the objective's `m_bUseChrono = true`). The user confirmed it shows.
  - Built, not yet confirmed on screen: overlay line "Time m:ss   Kills N   Style X" / "Last run: ...".
    The user saw a **purple shape** from the overlay (the transparent background isn't always transparent); it was closed. Check before using again.
  - ❌ Style score: Sifu's `UPlayerScoringComponent` exists on the player, but its score stays 0 even when switched on. Next idea:
    copy the setup of a challenge that shows the style score in its HUD (ask the user which one).
  - Arena runs end at the first death unless modifiers give more lives (the user plays with modifiers on purpose).
- **Medals (discussed 2026-11-28, waiting for the user's answers):** profiles = fixed presets so medals are fair.
  - Fixed-count profiles: medal by time to clear, ideally using the game's own 4 star thresholds (`m_ScoreThresholds`,
    "lower is better"; the Custom Level copied 41/30/23/20 from CHAL04A). The mod would write thresholds per profile.
  - Infinite profiles: medals by survival time and/or kills, given by the mod (overlay / window / file).
  - Custom settings = no medals, only best scores.
  - Open questions for the user: fixed presets?; what earns an infinite medal (time / kills / style)?; tiers (Sifu's 3 + golden
    star, or bronze/silver/gold)?; which profiles (name, count, at once, mix)?

### Phase 4: Choose the map *(a whole phase: each map repeats most of the v1.0.0 Dancefloor work)*
Custom Level is tied to one map because it's built from one specific challenge, which carries the map's whole package: map + layout
(spawn points, wave director, player start), the enemy bank (which enemy models load), and our fixes (layout copy with no opening
fight, 60 spawn points, an extra entry in the main map's layout list). **Each map needs the same package**, built from one of ITS
own real wave challenges.

The game has 15 arena maps: Red Room, Wuguan, Corridor, Hangar, Stairs, Dancefloor, Parking, Pit, Exposition, Rain, Snow Garden,
Rooftop, Server Room, Kitchen, Park (`Blueprints/Arena/Challenges/<H#_Name>/`).

Plan:
1. **Per-map build.** Turn `build.py` into a table with one entry per map (template challenge, layout, main map), so the same code
   produces a Custom Level for any map. For each map: find a challenge that's a **real wave fight** (`BP_ArenaWaveObjective` +
   Automatic waves, because names lie), then copy its layout, switch off placed fights, clone the spawners, and add the layout to that
   map's main-map list.
2. **Menu: 5 slots = 5 maps (recommended).** Use all 5 slots of the first Dragon card: "Custom Level: Dancefloor", "Custom Level:
   Rain", and so on. The settings window controls all of them. More than 5 maps = take over another card (never the Red Room card).
   - Rejected for now: one slot with a map dropdown in the window. It needs Lua to rewrite asset paths at runtime (risky, unproven in
     this UE4SS build) and the pak must hold every map anyway.
3. **Enemy types per map.** Each map's archetype bank only loads certain enemies. The window should show or limit the types each map
   supports, and the Lua pool-cap table (`CL_BANK_ROWS`) becomes per map.
Steps:
- **4a:** generalize `build.py` into a per-map table + get ONE second map working end to end (suggested: **The Rain**; note its
  wave spawners live in the main map, not the layout, so the method may need changes).
- **4b:** add the other maps one at a time (5 slots on the first Dragon card; more = another card, never Red Room).
- **4c:** polish: the window shows which map each slot is; the settings apply to all slots; per-map enemy-type limits.
- **Done when:** at least 2 maps can be picked from the menu, each with the full customization, no opening fight, and endless or
  fixed-count waves.

### Phase 5: Bosses *(research first, may be infeasible)*
- Since v1.3.0, the stronger enemies borrow the boss slots 7–11, so bosses and stronger enemies share those 5 slots. The mod's own
  enemy table (CLAUDE.md section 12b) could hold boss characters too (untested).
- Bosses are archetypes 7–11 but are likely scripted characters (phases, cutscenes, own levels).
- Check the archetype banks, `AAISpawner` (`BPF_SetSpawningClass`, `m_SpawningClass`, `UAIPhaseScenario`), and whether boss assets load in other levels.
- **Done when:** a clear yes/no with evidence. If yes, a `Bosses = { "Fajar" }` option.

### Phase 6: Real in-game UI and polish
- **In-game UI the standard way:** a Blueprint widget mod (built in the Unreal Editor 4.26, packaged as a pak, loaded by BPModLoader).
  Open questions:
  - BPModLoader says it doesn't support Sifu's folder layout.
  - Sifu's `.sig` file may mean the game rejects unsigned paks.
  - Needs the Unreal Editor (a multi-gigabyte download; ask the user first).
- First UI goal: a small green "InfiniteArena Active" in-game. Then: a **real, separate "Custom Level" tile** in the
  arena menu, with its own settings screen (map, enemies, max at once), replacing the external settings window.
- Verify the timer freeze on a timed arena. Difficulty ramp. In-game hotkeys to change settings live.

---

## Testing loop (how we work)
1. Edit `main.lua` / `config.lua` and save. The mod reloads by itself in the running game.
2. Wave changes: restart the arena from the pause menu (no game restart needed).
3. The user plays, watches the overlay, and presses **F8** (status to log) or **F7** (actors list). Then they report.
4. Read `ue4ss\UE4SS.log` (lines start with `[InfiniteArena]`) and fix.
- Overlay: `tools\overlay.bat` to start, `tools\overlay_stop.bat` to stop. Restart it after editing `overlay.ps1`.
  The game must be in borderless or windowed mode.
