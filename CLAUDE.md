# Sifu "InfiniteArena" mod: technical handbook for the next agent

Read [`README.md`](README.md) for the goal and roadmap. This file is the **verified technical state**:
paths, how things work, what was tested, and what does NOT work (so nobody repeats it).
Last updated: 2026-12-25. **Start with section 0** (the briefing); the numbered sections below are the detailed history.

---

## 0. Agent briefing (READ FIRST, updated 2026-12-25)

### The project in one paragraph
The user is building a Sifu mod (Epic build 6770, Unreal Engine 4.26.2) whose goal is a **fully customizable "Custom Level"
arena**: choose the map, enemy count (number or infinite), which enemy types (% mix or exact numbers, regular / Adv / mini-boss), how many fight at once, weapons, and more.
It has two parts:
- a **pak mod** (`Sifu\Content\Paks\~mods\CustomLevel_P.pak` + `.sig`) that adds the Custom Level challenge to the Arenas menu
  (Dragon row, first card `Arena.Batch.16`, slot 1; the map, club or The Rain, is chosen in the settings window), built by `SifuMod\work\build.sh` / `build.py`;
- a **UE4SS v4.0.0 Lua mod** (`ue4ss\Mods\InfiniteArena\Scripts\main.lua`, about 1,900 lines) that applies the settings live;
- plus an **external settings window** `Mods\InfiniteArena\tools\customlevel.ps1` (+ `customlevel.bat`; opens with F6 or when the
  Custom Level slot is highlighted) that writes `Mods\InfiniteArena\customlevel.lua`. **Since 2026-12-05 it ships INSIDE the mod
  folder** (repo: `mod\InfiniteArena\tools\`); main.lua finds it via `modDir`, so any install folder / OneDrive desktop works.
  `SifuMod\tools\customlevel.bat` is now only a dev shortcut to the installed Epic copy. Backups: `*.bak_windowpath`.
  Linux has its own window, `customlevel_linux.py` (tkinter, same folder). **Change both windows together.**

### Releases (snapshots with restore steps in `SifuMod\releases\<version>\VERSION.txt`)
- **v1.0.0**: Custom Level slot, endless/fixed waves, enemy mix, no opening fight.
- **v1.1.0**: number box for "fighting at once", weapons only on Servants/Grunts, weapon mix incl. knife (kodachi) + machete,
  60 spawn points (up to about 60 enemies; above about 12 many stand idle = Sifu AI design, accepted).
- **v1.2.0 (the user: "works perfectly")**: "Keep dead enemies" checkbox (section 14: impostor `ImpostorFadeTime` method).
- **v1.2.1** (2026-12-05, first GitHub release; no local snapshot): settings window inside the mod folder, normal arenas left alone.
  The Linux window came after it (first release with it: v1.3.0).
- **v1.4.0 (current release, 2026-12-25; new pak)**: bosses ("Bosses" tab, section 16), map choice club / The Rain in the settings window
  (section 17), boss health bar above the boss. The user: "it works". Not tested in game: one-phase bosses, several of one boss, "Join in",
  Infinite with bosses, The Rain with regular enemies, pause-menu restart on The Rain with the later start (not reported).
- **v1.3.1 (2026-12-24; Lua only, same pak as v1.3.0)**: the fight stays full. `clApply` wrote `m_iMinMaxInCombat` =
  (at once - 2 .. at once), and the game only sends new enemies once fewer than the MINIMUM are left, so 5 at once dropped to 3.
  Now minimum = maximum (the user confirmed it in game; the game's own waves use equal values too, e.g. 10..10).
- **v1.3.0 (2026-12-19; GitHub tag + release with the pak)**: weapons per enemy type, exact-numbers mode, Adv + mini-boss
  enemies (section 12b; new pak), Super Grunt removed. Scoring / medals are on hold until there's a finished product (the user).

### On hold: scoring (unfinished code that ships in main.lua; backup from before it: `SifuMod\main.lua.bak_v120plus`)
- Phase 3d scoring work (section 15 + README Phase 3d):
  - ✅ the game's own HUD timer in Custom Level (objective `m_bUseChrono = true`, set when settings are applied)
  - run tracker `clRun` (time/kills/style) -> `status.txt` -> overlay line; built, never seen on screen
  - style score = 0 (Sifu's `UPlayerScoringComponent` doesn't count in a wave challenge); open
  - XP-hook research (`StatsComponent:BPF_Add*XP` hooks: never called in arenas): can be removed
- Medals/profiles: design discussed, waiting for the user's answers (README Phase 3d lists the questions).

### Loading-screen problem of 2026-12-02 (loaded by itself; not reported again as of 2026-12-19)
- The user tried to load "the slums" (probably the story level The Squats / `Maps/Hideout1`; there is no "slums" map name in the
  pak list) and it **stayed on the loading screen**. At that moment: Sifu responding, CPU nearly idle, the mod's heartbeat
  (status.txt) still updating, no errors, no `[InfiniteArena]` line since 20:13:25 (settings applied in the menu), no new crash
  report. Whether the mod causes it is **NOT known yet**. Plan agreed to suggest: isolate step by step, each step reversible:
  (1) disable only our Lua mod (`Mods\InfiniteArena\enabled.txt` -> `enabled.txt.off`), (2) if still stuck, disable UE4SS
  (`Win64\dwmapi.dll` -> `dwmapi.dll.disabled`), (3) if still stuck, move the `~mods` pak out. Restart Sifu between steps.
  Note: before this project the mod was never tested outside arenas (story mode, other menus).
- **Update 20:20: it loaded by itself** after the user started pressing keys/clicking (maybe the tilde console key). The log shows the
  next level change at 20:19:54, about 5 min after the stuck one (20:14:36), with nothing from our mod in between. Most likely
  explanation: the game was waiting for window focus / input (the low CPU fits), not the mod. If it repeats: ask whether another
  window (e.g. the TopMost settings window) was in front, and try clicking into the game before the isolation steps above.

### Crash 2026-12-03 20:18:47 (normal Dancefloor CHAL04A run, NOT Custom Level)
- No Unreal crash folder and no UE4SS dump. Only Windows Error Reporting has it (Event Viewer > Application, Id 1000/1001;
  `C:\ProgramData\Microsoft\Windows\WER\ReportArchive\AppCrash_Sifu-Win64-Shipp_*\Report.wer`, no minidump kept):
  `ucrtbase.dll` offset `0x7286e`, code `0xc0000409`, data 7 = a deliberate `abort()` (fast fail), not an access violation.
- It happened in the same second as kill 24. A second crash with the same signature followed at **20:43:02**, in a Custom Level
  run while the user idled in the **pause menu** (game clock stopped at 20:42:20; the mod kept running, last trace "end (idle)").
- The same signature also exists from before UE4SS (2025-12-14, 2026-09-19), but that proves nothing: it only means `abort()`,
  which any code can call. (An earlier note here wrongly concluded "not the mod" from it.)
- **Likely cause: the MOD (thread race).** `LoopAsync` runs on a separate UE4SS thread. Two loops ran Lua there directly (the
  heartbeat `status.txt` writer and the `config.lua` watcher) while the game thread ran Lua too (hooks + `ExecuteInGameThread`
  work). A Lua state used by two threads at once gets corrupted -> unrecoverable error -> `abort()`. Evidence: at 20:27 the log
  showed `main.lua:1179: Function 'FindAllOf' cannot be called with 0 parameters` on a line that clearly passes one argument
  (the argument was lost mid-call). Explains crashes while idle (about 8 loops run every second, paused or not). Not 100% proven
  (no memory dump).
- **Fix 1 (2026-12-03):** both loops wrapped ALL their work in `ExecuteInGameThread` (`LoopAsync` only handed work over).
  Not enough: even that hand-off raced (a crash inside UE4SS + "Ref was not function" in the log).
- **Fix 2 (2026-12-03, current):** every loop is now `LoopInGameThreadWithDelay` (it runs on the game thread only). **Rule: never use
  `LoopAsync` / `ExecuteWithDelay` / `ExecuteAsync` in this mod; all Lua runs on the game thread.** (The comment above the config
  watcher in main.lua says the same.) Backup from before fix 1: `SifuMod\main.lua.bak_threadfix`.
- **Result:** no Sifu crash in Windows Error Reporting from 2026-12-03 evening to 2026-12-17 (checked; this includes a 400 s,
  66-kill Custom Level run on 12-17). The fix looks effective.
- 2026-12-15 00:15: one Unreal crash report (`UE4CC-Windows-33C0...`), while Sifu was CLOSING (Wwise audio shutdown, `~FAkBankManager`);
  no UE4SS in the call stack, so probably not the mod. No crash during play since the fix (checked 2026-12-24).

### The user's working rules (always follow)
- **Only ADD files; never modify or delete original game files**, so the mod can be removed cleanly. Pak overrides inside `~mods`
  (BP_ArenaSettings, Arena_Dancefloor_Main) are accepted.
- **Ask before downloading anything**: say the file, the source (official GitHub releases only) and the size.
- "Don't set up anything without permission", but **"as long as everything is revertable you are approved"**.
- **Short steps, one issue at a time.** Write the full name of every abbreviation in parentheses.
- Never capture the full screen (private chats are visible). Use they/them for the user.
- The user knows Sifu's gameplay very well: **ask them for game-design facts** (who carries weapons, which challenge shows what)
  instead of running big data surveys (they stopped one: "i can tell you myself").
- The user doesn't like the overlay's look: it showed as a **"purple" shape** on their screen (the Magenta TransparencyKey). It is
  closed; **don't start it again** without fixing that or asking.
- Don't touch the Red Room card (Batch.24): the user likes it.
- When asked to "save a release": snapshot into `releases\vX.Y.Z\` (lua, pak, tools, work, VERSION.txt) + update README/CLAUDE.md.

### How to work (verified)
- Lua edits hot-reload in the running game (about 1 s). Check `ue4ss\UE4SS.log` for `[InfiniteArena] Loaded.` and no
  `Error loading` / `ERROR`. There's **no Lua interpreter** on the PC: re-read edits. **Use the Edit tool for main.lua; never bash
  heredocs** (backslashes get eaten). Use forward slashes in Lua paths. A reload mid-edit can log a transient error: touch the file.
- Settings applied to the challenge are read by the game only **when a run starts** (restart the run to test).
- The pak can only be replaced **while Sifu is closed** (use a watcher that copies `work\out\CustomLevel_P.pak` + `.sig` once the
  game exits, verify with `cmp`).
- Crash reports: `%LOCALAPPDATA%\Sifu\Saved\Crashes\` (`CrashContext.runtime-xml`) and `ue4ss\crash_*.dmp`.
  Several crashes were inside UE4SS (Lua touching dead objects). **Rules learned the hard way:**
  - never keep UObject references between ticks (keep addresses, re-find with FindAllOf each tick);
  - never read nested object pointers of dying/pooled characters; never call UFunctions on the player's components while dead or
    during a level change; prefer plain property reads;
  - UFunction calls that return UObjects come back invalid in this UE4SS build (numbers/bools are fine);
  - BlueprintImplementableEvent (`BPE_*`) hooks and delegate "functions" can't be hooked; native UFunctions can.
- Big lesson from "Keep dead enemies" (15 test rounds): **find the game's real mechanism before forcing state**. Dead enemies are
  swapped for "impostor" body copies; blocking the character's removal created standing "ghosts".

### Where things are
- Paths, tools, pak pipeline: sections 2 and 10. Custom Level settings/applier: section 11. Versions/spawners: section 12.
- Bosses: section 16. Maps: section 17. Stronger enemies (Adv / mini-boss): section 12b. Current state + next steps: section 13. Keep dead enemies: section 14. Scoring/medals research: section 15.
- Roadmap (README): Phase 3c Randomizer (small) -> Phase 3d Scoring + medals (on hold) -> more maps for Phase 4
  (first version done) -> Phase 6 real in-game UI.

---

> ℹ️ UE4SS is ENABLED and the Custom Level pak is installed in `Sifu\Content\Paks\~mods\`. To switch UE4SS off: rename
> `Win64\dwmapi.dll` -> `dwmapi.dll.disabled`. To remove the pak: delete the `~mods` folder.

---

**Read `RESEARCH.md` too**: how Sifu is built (arena menu data, pak mods, lessons from the TailCoop mod), 2026-11-26.

## 1. Working rules (from the user, always follow)
- **Only ADD files.** Never modify or delete original game files. (UE4SS's own files and our mod files may be edited.)
- **Ask before downloading or installing anything.** Downloads: official GitHub releases only; say the file, the source and the size.
- Ask before changing settings outside our mod (e.g. `UE4SS-settings.ini`).
- **Short steps, one issue at a time.** Explain what you'll do, then do it.
- **Write out every abbreviation's full name in parentheses** the first time (e.g. HUD (Heads-Up Display)).
- The user can't paste screenshots. Don't capture the full screen (private chats are open). Capturing ONLY the
  UE4SS window via `PrintWindow` worked once.
- The user tests in-game and reports back. You read `UE4SS.log` and fix.

---

## 2. Paths
| What | Path |
|---|---|
| Game install (Epic build 6770, Unreal Engine 4.26.2) | `C:\Program Files\Epic Games\Sifu` |
| Executable folder | `...\Sifu\Binaries\Win64\` (`Sifu-Win64-Shipping.exe`, process `Sifu-Win64-Shipping`) |
| UE4SS v4.0.0 (added by us) | `Win64\dwmapi.dll` + `Win64\ue4ss\` |
| UE4SS log (read this after every test) | `Win64\ue4ss\UE4SS.log` (our lines start with `[InfiniteArena]`) |
| UE4SS settings | `Win64\ue4ss\UE4SS-settings.ini` |
| Class dump (C++ headers) | `Win64\ue4ss\CXXHeaderDump\` (`Sifu.hpp` = game classes, `Sifu_enums.hpp` = enums) |
| **The mod** | `Win64\ue4ss\Mods\InfiniteArena\` |
| Game crash reports | `%LOCALAPPDATA%\Sifu\Saved\Crashes\` (`CrashContext.runtime-xml` has the call stack) |
| Project folder (docs, tools) | `%USERPROFILE%\Desktop\SifuMod\` |
| UE4SS zip (kept) | `Desktop\SifuMod\downloads\UE4SS_v4.0.0.zip` (8,758,673 bytes) |
| Backup of an older main.lua | `Desktop\SifuMod\main.lua.bak` (before the pre-apply refactor) |

> **UE4SS is ENABLED** (`Win64\dwmapi.dll` present, checked 2026-12-02). To disable it: rename it to `dwmapi.dll.disabled`;
> to re-enable, rename it back.

**Uninstall everything:** delete `Win64\dwmapi.dll` and `Win64\ue4ss\`. **Disable only the mod:** delete `Mods\InfiniteArena\enabled.txt`.

### Mod folder contents
| File | Purpose |
|---|---|
| `Scripts\main.lua` | the mod (about 1,800 lines, one file) |
| `tools\customlevel.ps1` / `.bat`, `tools\customlevel_linux.py` | the settings windows (Windows / Linux) |
| `customlevel.lua` | Custom Level settings, written by the settings window |
| `customlevel_status.txt` | the mod's answer to the window (APPLIED / WAITING / ERROR) |
| `config.lua` | user settings (re-read live) |
| `enabled.txt` | empty file that makes UE4SS load the mod (we never touched `Mods\mods.txt`) |
| `originals.lua` | written by the mod: the arenas' ORIGINAL wave values (survives reloads) |
| `status.txt` | written every second: heartbeat for the debug overlay |
| `actors_dump.txt` | written by F7: all actors in the level by class |

**Probe mod (temporary research, 2026-11-26; switched off via `enabled.txt.off`, can be deleted):** `Mods\InfiniteArenaProbe\` (`Scripts\main.lua`, `enabled.txt`). It runs once per game
start in the menus and writes `probe_results.txt`: the arena list from `ArenaSettings.m_ArenaBatches`, the timer flags, a menu title
rename test on Rain CHAL01 (`m_Title`), and a `TMap:Add` enemy-type test (risky, runs last, undone afterwards). Delete the folder when done.

### Project folder contents
| File | Purpose |
|---|---|
| `README.md` | goal, status, roadmap |
| `CLAUDE.md` | this file |
| `INSTALLATION_GUIDE.md` | player install + update steps (Windows, Linux) |
| `RESEARCH.md` | how Sifu's arena menu and pak mods work |
| `mod\InfiniteArena\` | the mod itself (copied into `ue4ss\Mods\`) |
| `work\build.py` / `build.sh` | build the pak |
| `releases\` | local snapshots per version (not in git) |
| `convos.md` | resume commands for Claude Code sessions (not in git) |
| `tools\overlay.bat` / `overlay_stop.bat` / `overlay.ps1` | external debug overlay (start / stop / the script) |

---

## 3. UE4SS setup and settings we changed
In `UE4SS-settings.ini` (belongs to UE4SS, not the game):
- `ConsoleEnabled = 1`, `GuiConsoleEnabled = 1`, `GuiConsoleVisible = 1`: UE4SS console and debug window.
- `EnableHotReloadSystem = 1`: Ctrl+R reloads all mods.
- `EnableAutoReloadingLuaMods = 1`: **saving a file in `Scripts\` reloads the mod in the running game** (verified).
- `HookLoadMap = 0`: **REQUIRED.** With 1, the game crashes at startup inside UE4SS (`UEngine::LoadMap`).

Notes:
- v4.0.0 layout: only `dwmapi.dll` sits next to the exe, everything else is in `ue4ss\`.
- The GUI Dumpers tab has no "Dump Objects & Properties" button in v4.0.0. "Dump CXX Headers" works (already done).
- Harmless log noise: `BPModLoaderMod` error ("UE4SS does not support loading mods for this game") and
  `ProcessConsoleExec` hook failures.

---

## 4. Development loop (verified)
1. Edit `Scripts\main.lua` and save: UE4SS reloads the mod within about 1 s, with the game running.
   Check `UE4SS.log` for `Loaded.` and any `ERROR`.
2. Edit `config.lua` and save: the mod re-reads it every 2 s (`Config reloaded` in the log).
3. **Wave changes apply when an arena run starts.** Restart the arena from the pause menu; no game restart needed.
4. The user watches the external overlay (`tools\overlay.bat`): green = mod alive. **After editing `overlay.ps1`,
   restart the overlay** (`overlay_stop.bat`, then `overlay.bat`); it does not hot-reload.
- There is **no Lua interpreter on this PC** for syntax checks. Re-read your edits carefully. A syntax error shows
  in `UE4SS.log` right after the reload.
- Editing via shell (`sed`, `mv`) makes the Edit tool demand a re-read. Prefer the Edit tool on main.lua.
- Be careful with heavy calls: `FindAllOf("TextBlock")` twice a second tanked FPS (frames per second).
  Never scan large classes per tick.

---

## 5. How the arena works (verified findings)

### Data
- Each arena challenge is a **challenge description class default object (CDO)**, e.g.
  `/Game/Blueprints/Arena/Challenges/H3_TheRain/TheRain_CHAL01_Wave.Default__TheRain_CHAL01_Wave_C`
  (class `UArenaChallengeDescription`, see `Sifu.hpp`).
  - `m_RefillDescription.m_Waves` = TArray of `FAIWaveParams`: `m_WaveName`, `m_ArchetypesBuckets`
    (TMap: `EAIArchetype` -> `{m_iNumberInBucket, m_iMaxInCombat, ...}`), `m_iMinMaxInCombat`, `m_RelatedAISituation`.
  - Waves with an **empty** bucket list are "placed" fights: enemies come from level spawners / `BP_AiSituation`. They can't be edited this way.
  - Lua: TArray is 1-based (`waves[idx + 1]`); TMap via `:ForEach(function(k, v) ... k:get(), v:get() ... end)`;
    struct fields can be written (`v:get().m_iNumberInBucket = 9999` works).
- **Objective:** `BP_ArenaWaveObjective_C`, a subobject of the challenge CDO (`objective:GetOuter()` = the challenge).
  `m_iFinalWaveIndex` decides when the round ends.
- Enemy types (`EAIArchetype`): 1 Servant, 2 Grunt, 3 Flashkick, 4 BigGuy, 5 Bodyguard, 6 Firedisciple,
  7 Fajar, 8 Sean, 9 Kuroki, 10 Fengjie (Jinfeng), 11 Yang.
- Other relevant classes (see `Sifu.hpp`): `AAIWaveRefillDirector` (runs the waves, `BP_WaveRefillDirector_C`),
  `AAIWaveSpawner` / `AAISpawner` (spawn points), `AArenaGameMode` (`BPF_TriggerEndArena`), `UArenaSettings`,
  `UArenaManagerBlueprintHelper` (static helpers), `UBaseArenaObjective` (chrono = timer).

### Behaviour
- **The game reads wave data only when a run STARTS.** Edits mid-run apply to the next run.
- Edits to the challenge CDO **persist in memory for the whole game session** (reset when the game closes).
- **The challenge CDO is already loaded in the menus** (found about 8 s after game start) -> it can be edited before the run.
- A **pre-hook on `/Script/Sifu.ArenaWaveObjective:OnWaveAndSituationComplete`** fires reliably on every wave end
  (`self` = objective, param = wave index). Raising `m_iFinalWaveIndex` there stops the round from ending.
- `/Script/Sifu.AIWaveRefillDirector:OnAIDownDetected` = reliable kill counter.
- Test arena: **The Rain, challenge 1** (`H3_TheRain/TheRain_CHAL01_Wave`): 4 rounds. W1 placed, W2 = 2 Servant + 2 Grunt,
  W3 = 1 Grunt + 2 Servant, W4 placed (2 BigGuys + a mini-boss). Observed kills per round: 7 / 5 / 5 / 3.
  Data and kills don't fully match (rounds 2–3 seem to also include placed enemies).

### Does NOT work (don't retry without a new idea)
- `AIWaveRefillDirector` `BPF_StartWave` / `BPF_CancelCurrentWave` / `BPF_SetRefillEnabled`: no effect once the sequence ended.
  `BPF_IsWaveInProgress` always false. Hooks on `BPE_OnWaveStarted`, `BPE_OnWavesSequenceComplete`, `BPE_OnRefillSequenceStarted` never fire.
- `FindAllOf("ArenaWaveObjective")` doesn't find the objective. Get it from the hook's `self`.
- Editing wave data mid-run (only affects the next run).

---

## 6. UE4SS quirks on Sifu (important)
- **UObject return values from UFunction calls come back INVALID.** Seen with `GameplayStatics:GetPlayerController`,
  `WidgetBlueprintLibrary:Create`, `CanvasPanel:AddChildToCanvas`. Numbers and bools return fine.
  Use `FindFirstOf` / `FindAllOf` / `StaticFindObject` / property reads instead.
- **BlueprintImplementableEvent hooks don't fire** (e.g. `BPE_*`, `HUD:ReceiveDrawHUD`).
- Reading raw `TextBlock.Text` on all widgets **crashed the game** (access violation inside UE4SS).
- `IsInViewport()` / `IsVisible()` / `GetText()` on HUD widgets returned false or empty everywhere. Not trustworthy.

### In-game UI attempts (all failed, all switched off)
1. `UInGameNotification:BPF_PushNotification(UMessageNotification)`: swallowed. The InGameNotification subclasses
   are all special-purpose (Currency, XP (experience points), HighScore, AgeDeathCounter, CustomOn, ComboXP).
2. Showing `BP_HUD -> BP_NotifWidget` (NotifTitle / NotifDescription): nothing visible. That HUD reports not in viewport, and its texts are empty.
3. Own widget: `UserWidget` is **abstract**. A raw `StaticConstructObject` widget plus `AddToViewport` showed nothing. `Create` returns invalid (quirk above).
   Fallback with a borrowed concrete class (`BP_Btn_Input_C`) also showed nothing.
4. `HUD:ReceiveDrawHUD` + `DrawText`: the hook never fires.
- The code for 1–4 is still in `main.lua` but inactive (`ShowMessages = false`; `OverlayMethod = "hud"`, whose hook never fires).
- **Working substitute:** the external overlay (section 7). **Real fix to research:** a Blueprint widget mod (README Phase 6).

---

## 7. External debug overlay (verified working)
- `tools\overlay.bat` starts `overlay.ps1` (hidden PowerShell): a transparent, click-through, always-on-top WinForms label
  that follows the Sifu window (left edge, 40% down).
- It reads `Mods\InfiniteArena\status.txt` (key=value, written every 1 s by the mod):
  `time, enabled, mode, inArena, kills, endlessRound, lastWaveDone, arena, preApplied`.
- Green "InfiniteArena Active" (+ kills / endless round in an arena, or "ready: <arena> (round N endless)" in menus).
  Grey "not running" when the heartbeat is older than 3 s.
- Only visible over the game in **borderless or windowed** mode.
- `tools\overlay_stop.bat` kills it (it matches processes with `overlay.ps1` in the command line). It can run twice by accident; stop kills all copies.

---

## 8. main.lua structure (top to bottom)
1. Config: `defaults`, `loadConfig()` (merges `config.lua` over defaults), `cfg`, `log` / `vlog`.
2. Helpers: `isLive` (skips objects named `Default__*`), `findLive(class)`.
3. In-game messages (inactive): `notify()` queues, `flushMessages()` -> `showHudPopup()` (BP_NotifWidget attempt).
4. Widget overlay (inactive), `onDrawHud` (hud-draw attempt), `updateOverlay()` (only for `OverlayMethod = "widget"`).
5. `safe(where, fn)`: pcall wrapper that logs each new error once.
6. State: `state` table (`objAddr, origFinal, lastCompleted, kills, endlessIdx, finished, ...`), `resetState()`.
7. Hooks: kill counter; wave-complete pre-hook (adopts the objective); diagnostic `BPE_*` hooks (never fire).
8. Originals persistence: `realFinalByName`, `origBuckets`, `savePersist()` -> `originals.lua`, loaded at startup.
9. Endless wave: `finalWaveBuckets()` (last wave WITH a bucket list, up to the real final wave), `makeChallengeEndless()`,
   **`preApplyConfiguredArena()`** (edits `cfg.Arena` in the menus every 5 s), `makeFinalWaveEndless()`, restore functions.
10. `adoptObjective()`: on a new objective, record the real final wave, set `m_iFinalWaveIndex = 999999`, apply endless.
11. `tick()` every 500 ms (game thread): director gone -> left the arena (restore if `RestoreOnExit`, pre-apply);
    new director -> new run; find the objective; pause chrono; kill-target end; "restart" mode (dead code path in practice).
12. Live config watcher (2 s), hotkeys (F7 actors dump, F8 status; 2 s debounce), heartbeat writer (1 s).
13. Custom Level (most of the second half): `clPlan` (settings -> numbers per enemy kind), `clApply` (writes the wave), `clWriteTierSlots`
    (stronger enemies), `clSetPoolCap`, `clOpenWindow` (F6 / menu), keep dead enemies, run tracker, tier loop (1 s, at the end).

### Config keys (`config.lua`)
`Enabled`, `FreezeTimer`, `EnemyCount` ("infinite" or a number), `Arena` ("<Folder>/<Challenge>"), `Mode` ("longwave"),
`EndlessWaveSize` (9999), `RestoreOnExit` (false), `LoopMode` (restart mode only), `DumpKey` (F7), `StatusKey` (F8),
`ShowOverlay` / `OverlayText` / `OverlayX` / `OverlayY` / `OverlayFontSize` / `OverlayScale` / `OverlayMethod` (in-game overlay, not visible),
`ShowMessages` (false), `Verbose` (true).

### Untested
- `FreezeTimer` (`BPF_PauseChrono`): the test arena has no timer.
- `EnemyCount` as a number -> `ArenaGameMode:BPF_TriggerEndArena`.
- `RestoreOnExit = true` path.

---

## 9. Next step (OLD, superseded: see section 13)
**Test build v3 of the Custom Level pak (section 10).** The user starts Custom Level (Dragon row, first card, first slot) and
reports whether enemies keep spawning. Read the `[EnemyDiag]` lines in `UE4SS.log`. Then: add the TOP spawners and the enemy-type mix,
then remove the temporary diagnostics. (The old "Phase 2 arena list" isn't needed any more: the full list is in the pak, see section 10.)

---

## 10. Pak mod "Custom Level" card (2026-11-26)
**Status:** v2 tested. The slot shows and the challenge loads the Dancefloor, but after 4 kills NOTHING spawned again.
`[EnemyDiag]` showed 0 active AI and 115 idle in the pool, so the pool isn't the problem: the wave never requests enemies.
**v3 installed, NOT tested yet** (wave rebuilt from the Dancefloor's own "INF" wave, see below).

### Install / remove
- Installed: `Sifu\Content\Paks\~mods\CustomLevel_P.pak` + `CustomLevel_P.sig` (a copy of the game's sig). **Remove = delete the `~mods` folder.**
- The pak only loads at game start. The game LOCKS the pak while it runs, so close Sifu before installing.
- **Rebuild + install:** `cd SifuMod/work && sh build.sh` (Git Bash). It refuses to install while the game runs. All settings are at the top of `build.py`.

### Facts verified in-game
- A `~mods` pak with a copied `.sig` **loads** on the Epic build 6770 (the challenge appeared in memory and in the menu).
- **The Arenas menu is fixed: 24 card widgets x 5 challenge slots** (designed into `BP_Menu_ArenaSelection` / `Bp_ChallengeList`).
  A 25th card loads as data (ArenaBatchesData=25) but has no widget, so it never shows. So the mod REPLACES a slot.
- Cards 0-14 = category `Arena.BatchCategory.Tiger` (full: 15 is the enum maximum). Cards 15-23 = `Arena.BatchCategory.Dragon`.
  Tags `Arena.Batch.01`..`24`. The card/slot picture comes from the challenge's own `Texture` property.

### Contents (v3)
- `BP_ArenaSettings`: card `Arena.Batch.16` (first Dragon card, 0 stars), slot 1: `TheHangar_CHAL06_NTargets` -> `CustomLevel_Wave`.
  The other 4 slots are unchanged. **Do NOT use card Batch.24 (Red Room): the user likes it.**
- New challenge `/Game/Blueprints/Arena/Challenges/Custom/CustomLevel_Wave` = a copy of `TheRain_CHAL01_Wave` (wave objective) with paths
  swapped to the Dancefloor:
  - map `Arena_TheDancefloor_LD`, sublevel + refill director `Arena_TheDanceFloor_CHAL01A`
  - bank `ArchetypeBank_TheDancefloor_CHAL01`, picture `UI_Pola_Dancefloor_CHAL01`, tag `Arena.H2.TheDanceFloor`
  - title "Custom Level" (FText Base history), outfit override removed, final wave index 0
- Its single wave = the Dancefloor CHAL01 **"INF"** wave:
  - counts **-1 (the game's native infinite)**: Servant max 4 + Grunt max 2
  - in combat 4..6, delay 3-4 s, tag BOT
  - the only change: `m_eStartWaveType` OnAnEvent -> **Automatic**
- v2 (failed) used the Rain's W2 with counts 9999, tags TOP+BOT, in combat 3..5 and delay 0-1 s.

### Dancefloor CHAL01A layout (read from the .umap)
- `BP_WaveRefillDirector_CHAL01` lists 12 `BP_AIWaveSpawner_C`:
  - 7 tagged `Arena.H2.TheDanceFloor.BOT`: Backdoor1/2, Backstage, CornerBar (archetype mask 110), Entrance, PrivateStage, Toilet
  - 5 tagged `...TOP`: BackStairs, DJ, PrivateStage, VIPBar, VIPEntrance
- Also 7 `BP_AiSituation_C` + 23 `BP_AISpawner_C` (placed fights). The 4 enemies in the v2 test were probably these.
- Dancefloor CHAL01 waves: TOP and BOT (3 Servant + 1 Grunt each), INF (-1 / -1). All OnAnEvent (started by the capture-point objective).
- The Rain CHAL01 sublevel has NO wave spawners of its own (they're in the main map), and its waves use empty tags.

### Tools and files
- Tools (official GitHub): `tools\fmodel\FModel.zip` (unused), `tools\uassetgui\UAssetGUI.exe` v1.1.0, `tools\repak\bin\repak.exe` v0.2.3 (sha256 verified).
- Read the game pak: `repak --aes-key <SIFU_AES_KEY> list|unpack <pak> -o <dir> -i <path>`
  (the key is on the Sifu modding wiki; kept out of this public repo)
  (key from the Sifu modding wiki). The full file list is in `SifuMod\pak_list.txt` (79,253 files).
- UAssetGUI CLI: `UAssetGUI.exe tojson|fromjson <in> <out> [VER_UE4_26] Sifu`, with env `DOTNET_ROLL_FORWARD=Major` (built for .NET 8; the PC has .NET 9).
- Mappings: `work\Sifu.usmap` (UE4SS GUI -> Dumpers -> Generate .usmap). Needed for `BP_ArenaSettings` (struct-keyed TMaps). UAssetGUI only
  reads mappings by NAME from `%LOCALAPPDATA%\UAssetGUI\Mappings\Sifu.usmap` (copied there; delete to undo).
- Verified: untouched originals round-trip byte-identical through UAssetGUI JSON.
- `work\extracted\` = original game files, `work\json\` = their JSON + generated JSON, `work\stage\` = the pak tree, `work\out\` = the built pak.

### Lua side during this test
- Probe mod off (`InfiniteArenaProbe\enabled.txt.off`). Lua config `Arena = ""` (no pre-edit; the pak wave is infinite by itself).
- TEMPORARY diagnostics appended to the end of `main.lua`:
  - `[CardDiag]`: settings / menu card data, every 3 s
  - `[EnemyDiag]`: active AI / idle pool / spawner names, every 2 s in an arena
  - The backup from before them is `SifuMod\main.lua.bak2`. Remove them once done.

### v3 test result (2026-11-26 22:27): CRASH inside UE4SS (not the pak)
- The call stack is all UE4SS (`EXCEPTION_ACCESS_VIOLATION reading 0x18`) a few seconds after the first kill. Cause: the `[EnemyDiag]` loop
  (`FindAllOf("FightingCharacter")` + reading `m_AIComponent.m_Spawner` on a dying/pooled character). **Never scan characters like that.**
  Both diagnostics were removed (main.lua restored from `main.lua.bak2`; the crashing version is kept as `SifuMod\main.lua.crashed_diag`).
- Before the crash, EnemyDiag showed the 4 active enemies came from PLACED spawners (`BP_AISpawner_C1_GruntCB2..5`, the sublevel's
  situations), NOT from the wave spawners. So in v2 AND v3, **our wave never starts**. The cause is still unknown (the native INF wave
  data is valid; the hardpoint objective normally starts waves by name with an event).
- Test added: **F9** in an arena = `director:BPF_StartWave(0)` + `BPF_SetRefillEnabled(true)`, logging `BPF_IsWaveInProgress` /
  `BPF_GetAIRemainingInCurrentWave` before and after. Result pending.

### F9 / AUTO test result (2026-11-26 22:34) and the real fix: v4
- On CHAL01A, `BPF_StartWave(0)`, `BPF_SetRefillEnabled(true)` and `BPF_StartWaveByName("W1")` all did nothing (waveInProgress=false,
  remaining=0, no spawns). The F9 key never fired at all (unknown why); an automatic version ran instead.
- **Root cause: CHAL01A is a capture-point layout.** Its waves are started only by capture-point events.
- **Challenge names lie.** Survey of all 9 Dancefloor challenges (objective class / layout / waves):
  - CHAL01, 02, 09 = capture point (OnAnEvent waves)
  - CHAL03, 05 = targets with placed fights only; CHAL08 = targets with Automatic -1 waves
  - **CHAL04A_HardPoint, CHAL06_Ntarget and CHAL07_HardPoint = `BP_ArenaWaveObjective` with Automatic waves** (real wave challenges)
- **v4 (built, awaiting test):** template = `TheDanceFloor_CHAL04A_HardPoint`:
  - layout `Arena_TheDanceFloor_CHAL04A`, director `BP_WaveRefillDirector_CHAL04`, start `BP_ArenaPlayerStart_Entrance`
  - bank `ArchetypeBank_TheDancefloor_CHAL04` = Servant, Grunt, BigGuy, Flashkick, Bodyguard, Firedisciple
  - one wave (copied from its wave 0, Automatic, with the opening placed fight `BP_AiSituation_P`): Servant -1 (max 4),
    Grunt -1 (max 2), Flashkick -1 (max 1), BigGuy -1 (max 1); in combat 6..8; final wave index 0
  - the enemy mix is set at the top of `build.py` (`ENEMIES`)
- The AUTO test block at the end of main.lua only triggers in CHAL01A, so it's inert now. Remove it later.

### v4 RESULT (2026-11-26): ✅ WORKS - endless wave on the Dancefloor from the menu slot
- The user saw: infinite enemies. It starts with CHAL04A's placed opening fight (`BP_AiSituation_P`), then the endless refill
  ("looked like wave 1 turning into wave 2"). The HUD (Heads-Up Display) always shows "final wave" (one wave, final index 0).
- Unwanted: CHAL04A's challenge modifiers were copied (`m_CheatsWithArgument`). Every challenge has `Cheat.UnlockAllSkills` +
  `Cheat.UnlockAllShrineEffects`. CHAL04A adds GoldenBat, UnlimitedThreats, LargeHitboxes, DamageHealthOnly, MCNoHealthRegen.
- **v5 (built, not installed: the game was running):** `MODIFIERS` setting in build.py (default: only the standard two) and an
  `OPENING_FIGHT` switch (default True).

---

## 11. Custom Level customization (built 2026-11-26, works)
User request: enemy count (number or infinite), weapons on/off (random weapons), enemy types by percentage with a slider per type (no bosses).
**Settings window = external** (the user approved; in-game UI is impossible without the Unreal Editor).

- **Pak v6** (`build.py`): the Custom Level wave contains **all 6 types** (Servant, Grunt, Flashkick, BigGuy, Bodyguard, Firedisciple).
  Each has a weapon pool: Bottle, WoodenStick, WoodBat, BoStaff, MetalBat (50 each; class imports copied from CHAL02 / CHAL06),
  `m_iWeaponSpawnFrequency` 1..2 (the value the game's own CHAL02 uses). Defaults are overwritten by Lua.
- **Settings file:** `Mods\InfiniteArena\customlevel.lua` (`Infinite`, `Count`, `MaxAtOnce`, `Weapons`, `Mix = {type = share}`).
  - **Exact numbers mode (2026-12-17):** `MixMode = "exact"` + `Exact = {type = n}` (default `"percent"` = use `Mix`). With
    Infinite, n = how many of that type fight at once (MaxAtOnce = the sum); with a fixed count, n = how many of that type in
    total (Count = the sum; at once per type = share of MaxAtOnce). Both windows have a "Switch to exact numbers" button next to
    ENEMY MIX; Mix and Exact are saved separately, so switching loses nothing. The window never writes the sum into the
    Count / MaxAtOnce box (that overwrote the user's value when Infinite was toggled): the derived box is hidden and its label
    shows "N enemies (sum of the numbers below)" (the user chose this over capping the numbers at MaxAtOnce). Lua: `clPlan()`. Window backups:
    `SifuMod\customlevel*.bak_exactmode`.
- **Lua applier** (end of main.lua): every 2 s, if the file changed or the challenge object (re)appeared AND no arena is loaded,
  write into `Default__CustomLevel_Wave_C`, wave 1:
  - per type: share = Mix/total. Max at once = round(share x MaxAtOnce), at least 1 if active.
  - count: infinite -> -1 for active types, 0 for inactive. Fixed -> largest-remainder split of Count.
  - weapons: per weapon share and only the weapons that type uses (`CL_ARMED`, section 12); 0 = off.
  - wave `m_iMinMaxInCombat` = (MaxAtOnce .. MaxAtOnce) since v1.3.1 (the minimum is capped by the sum of the types' own maximums; it was MaxAtOnce-2). Objective `m_iFinalWaveIndex` = 0.
  - result -> `customlevel_status.txt` (APPLIED / WAITING / ERROR) + UE4SS.log "Custom Level settings applied".
- `adoptObjective` / `makeFinalWaveEndless` skip any objective inside `CustomLevel_Wave` (no 999999 final wave, no 9999 counts),
  so a fixed count ends the arena normally.
- **Window (as of v1.3.0):** `Mods\InfiniteArena\tools\customlevel.ps1` (WinForms): percentages or exact numbers per type, Adv / Mini-boss
  boxes, Infinite / count and fighting at once (1-999), weapon mix, keep dead enemies. Saves with **Apply** and shows the mod's status line.
- Removed: the temporary F9 / AUTO test code (backup before removal: `SifuMod\main.lua.bak3`).
- **Unverified assumptions to check in the first test:** count 0 + max 0 really disables a type; weapon number 0 really means
  "no weapons"; the meaning of `m_iWeaponSpawnFrequency`; writing the `FInt32Range` fields from Lua works.

### First test of section 11 (2026-11-26 23:13): the Lua mod did NOT LOAD
- `main.lua:912: invalid escape sequence near '"\c'`: a bash heredoc collapsed `"\customlevel.lua"` into `"\customlevel.lua"`.
  **Lesson: never append Lua through bash heredocs/python-in-bash when the code holds backslashes. Use the Edit/Write tools,
  and prefer forward slashes in Lua paths** (`modDir .. "/file"` works on Windows).
- After ANY main.lua change, check UE4SS.log for "Error loading script" (there's no Lua interpreter on this PC).

### Changes after that test (user requests)
- Settings now apply **at any time, also during a run** (the game copies the wave data when a run starts, so a mid-run edit takes
  effect at the next start/restart). The status says "restart the run to use them" when in an arena.
- Window: an **Apply** button (no auto-save; an "unsaved changes" hint), **TopMost**, **single instance** (named mutex
  `SifuCustomLevelSettingsWindow`).
- Lua opens the window via `os.execute('start "" powershell ... -File customlevel.ps1')`:
  - **hotkey F6**
  - **menu event:** every 1 s in the menus, `FindAllOf("Bp_Arena_Challenge_Entry_C")`; the entry with `IsInFocus` whose `Challenge`
    is CustomLevel_Wave -> open once per focus.
- Untested: whether `os.execute` exists in UE4SS's Lua, and whether F6 fires (F9 never fired in an earlier test).

### Opening fight removal + crash (2026-11-26 23:3x)
- The user: the customization works well, but CHAL04A's placed opening fight still came first.
- Clearing the wave's `m_RelatedAISituation` (build.py `OPENING_FIGHT = False`): **no effect**. The situation `BP_AiSituation_P`
  in the layout has `bSpawnAtBeginPlay = true`, so it spawns by itself.
- Lua `BPF_UnSpawnSituation()` on it during the first 15 s: logged once, the **enemies still appeared**, and that run **crashed**
  about 70 s later (PhysX / APEX Destructible access violation in `FPhysScene_PhysX::SceneCompletionTask`; cause not proven,
  maybe the unspawn). That Lua block is now disabled (`do return end`). Don't re-enable it.
- **v7 (installed 23:40, awaiting test):** the pak ADDS its own copy of the layout, `Arena_TheDanceFloor_CustomLevel.umap` (same folder),
  with `BP_AiSituation_P.bSpawnAtBeginPlay = false`. All names are renamed, including the level script class; `_BuiltData` still points
  to the original. The challenge's sublevel, director and player start paths point to the copy. The original CHAL04A round-trips
  byte-identical, and the copy is generated in build.py (`LAYOUT` / `CUSTOM_LAYOUT`).
- Possible risk: the layout's level script (TriggerBox_Chal04 overlap event) may expect the opening fight.

### v7 result: enemies never came. Cause, and v8
- The log never showed "Wave director found": **the layout copy never loaded.**
- Cause (verified in the file): `Arena_Dancefloor_Main.umap` (the Dancefloor persistent map) holds a FIXED list of its 9 challenge layouts
  as `LevelStreamingDynamic_0..8` exports (60-68, outer = the World export 117). A challenge can only activate a layout from that list.
  The World export's properties are raw `Extras`: int32 PersistentLevel (43), int32 0 (ExtraReferencedObjects),
  int32 25 + 25 export indices (StreamingLevels).
- **v8 (built 23:5x, installs when Sifu closes):** the pak also carries a patched `Arena_Dancefloor_Main` (an override, like
  BP_ArenaSettings; removable with `~mods`). It adds `LevelStreamingDynamic_9` (a copy of CHAL04A's entry) -> our
  `Arena_TheDanceFloor_CustomLevel`, appended to the World's list (26). The original round-trips byte-identical.
- To check next test: enemies come and there's no opening fight; also that a NORMAL Dancefloor challenge still works
  (all entries have bShouldBeLoaded = true in the file, so the game must pick the active one at runtime).
- **v8 RESULT (2026-11-27): ✅ WORKS.** The user: "seems to be working very well": the customized enemies come, with no opening fight.
  Still to confirm: a normal Dancefloor challenge is unaffected by the extra streaming entry.

---

## 12. Versions
- **v1.0.0 (2026-11-27)** = the first working release (sections 10-11, pak v8). Snapshot: `SifuMod\releases\v1.0.0\` (pak, Lua, window,
  build scripts, and VERSION.txt with restore steps).
- **v1.1.0 (in progress, Lua + window only, no pak rebuild):**
  - "Fighting at once" is a number box (1-99) instead of a slider.
  - **Only Servants and Grunts carry weapons** (the user's game knowledge: Flashkick, BigGuy, Bodyguard and Firedisciple never do).
    Lua `CL_ARMED`; other types' `m_iWeaponNumber` = 0.
  - **Weapon mix**, `WeaponMix = {Bottle, WoodenStick, WoodBat, BoStaff, MetalBat}` in customlevel.lua, with sliders like the enemy mix.
    Each weapon's `m_iWeaponNumber` = round(share x 50), at least 1 if > 0. Matched by `m_WeaponClass:GetFName()` (`CL_WEAPONS` map).
    The status line warns if a weapon class isn't recognised.
  - The user asked NOT to survey the game's challenges for weapon data (they know it). Don't re-run that survey.
  - **Superseded 2026-12-17 (the user asked for this survey):** weapons are per enemy type, not "Servant/Grunt get all".
    All 121 arena challenges (`work\survey_json\`) were tallied for enemy-type/weapon pairs used in waves:
    Servant = bottle, wooden stick, wood bat, metal bat, machete (+ bamboo stick, pipe, snowball; not in our pak);
    Grunt = bottle, wooden stick, wood bat, metal bat, **knife**, machete (+ bamboo stick, pipe);
    **Firedisciple = bo staff only**; Flashkick / BigGuy / Bodyguard = none. Bo staff is never on Servants or Grunts; the knife
    is never on Servants. main.lua `CL_ARMED` is now a per-type table of allowed weapons (backup before:
    `SifuMod\main.lua.bak_weaponrules`). The status line warns when no chosen type can use the chosen weapons.
- **Knives (v1.1, pak rebuilt, installs when Sifu closes):** `BPWeapon_Kodachi_C` ("Knife (kodachi)": this IS the game's knife, there's
  no other) and `BP_Weapon_Machete_C`, under `LDIngredients/Weapons/BladeFamily/`. No template challenge imports them, so build.py
  clones the bottle's import pair with the new names. Boss-only blades left out: Kuroki's `ShiroizuDagger*`, Fajar's machete.
- **Concurrent-enemy cap (the user wants 50+ in the fight; attacking isn't needed):**
  - `UGlobalAISettings.m_iArenaMaxAICharactersPerPool` (`/Script/Sifu.Default__GlobalAISettings`) = **10** (read live).
  - Theory (not proven): an arena pre-creates one pool per row of the archetype bank (115 idle seen = about 13 rows x 9-10).
    So a type can have at most rows x 10 alive.
  - Rows in `ArchetypeBank_TheDancefloor_CHAL04` (parents Bank_H1_junky / H2_Club / H2_Cult / H2_Fighters): Servant 4, Grunt 3,
    Flashkick 2, BigGuy 2, Bodyguard 1, Firedisciple 1 (spawn params 16/19/4/4/1/7).
  - Lua (`clSetPoolCap`): when applying the Custom Level, cap = max(10, ceil(type max / type rows)), limited to 60
    (`CL_POOL_LIMIT`). It goes back to 10 when another challenge is focused in the menu. Shown in the status as "Pool cap N".
  - If this theory is wrong, the pool may be per spawn param (51 here); then the cap would be much higher already.
    Other untested limits: 12 wave spawners (no per-spawner limit property found), and the wave `m_iMinMaxInCombat`.
- **50-enemy test (2026-11-27 00:24):** 50 at once (25 Servant + 25 Grunt) -> about **12-13 enemies** (screenshot). The pool cap stayed 10
  (25/4 and 25/3 both fit), so the pool theory isn't the limit here.
  - **Real cause (from the class dump):** `AAISpawner` has ONE `m_SpawnParams` and one spawned AI, so **one enemy per spawner**,
    and CHAL04A's layout has 12 wave spawners.
  - **Fix (pak, build.py `SPAWNER_COPIES = 4`):** each of the 12 `BP_AIWaveSpawner_C` is cloned 4x at the same spot (`CLSpawner_1..48`;
    clone = spawner + RootComponent + AIActionPlaySequence subobject, indices remapped). The clones are appended to `LevelExport.Actors`
    + its CreateBeforeSerializationDependencies, and to the director's `m_WaveSpawners` (soft path `PersistentLevel.CLSpawner_N`).
    Read back OK: 60 spawners, 98 level actors.
  - Risks: two enemies spawning on the same spot (overlap) and performance. Not tested yet; installs when Sifu closes.
- **Clone stagger (user request: no two enemies on one spot):** each clone gets `m_fSpawnDelay` = (copy+1) x `SPAWN_STAGGER` (0.75 s), so
  0.75 / 1.5 / 2.25 / 3.0 s; the originals keep their default. Added as a FloatProperty. Read back OK. Untested whether wave spawners
  honour `m_fSpawnDelay` (it's an AAISpawner property). If not: offset the clones' RootComponent RelativeLocation instead.
- **60-spawner test (2026-11-27):** the user: "I think it works" (many more enemies). But **some enemies just stand idle** after spawning.
  They can be hit and moved, they just don't act.
  - Not a spawn bug, according to the user ("it has to do with Sifu's AI and too many enemies").
  - Research: `UGlobalAISettings.m_MaxIndirectOponentPerDominationGauge` (int32[4]) = how many enemies may pressure the player without
    an attack ticket. The Lua read of the CDO gives [0] = 0 (UE4SS only exposes element 0 of C-style static arrays, so the other
    3 can't be read or written from Lua). No live instance exists (FindAllOf = none), and it's not in any Default*.ini.
  - `BP_UnlimitedThreats` (the "Unlimited threats" modifier) sets it to only **3/3/3/3** and overrides the attack tickets.
    So by design only a handful of enemies engage, and the rest wait.
  - Side finding: the door spawn points each play their own door sequence (`BP_SpawningSequence_*`, which live in the main
    `Arena_TheDancefloor_LD` level); the clones share them. TOP_BackStairs + TOP_VIPEntrance have no sequence.
  - The wave spawners never set `m_eGlobalBehaviorAtSpawn` in any Dancefloor layout (the class default applies).
  - Open: make waiting enemies move/engage (attack-ticket data, positioning), scoped to the Custom Level.

## 12b. Stronger enemies: Adv + mini-boss (started 2026-12-18, released in v1.3.0)
**How it works now (summary; the rest of this section is the history):**
- A tier = the game's own scenario for that type (`<Type>_Scenario_ArenaAdv` / `_ArenaMiniboss`; the Servant has none).
- Waves only count enemies per `EAIArchetype` slot, so each tier in use borrows one of the 5 boss slots 7-11 = at most 5 at once.
- Pak: our own table `Bank_CustomLevel_Tiers` is a parent of our arena bank, and all wave spawners accept slots 7-11. The challenge class
  holds a reference to the table (`m_CLTierTable`), so it's loaded in the menus.
- Lua writes the slots into that table BEFORE the run starts (`clWriteTierSlots`), and the numbers into the wave (`clApply`).
- Open: percent mode and fixed counts with tiers, Adv Bodyguard / Firedisciple, weapons on tiers, and the BigGuys with the "Stronger
  enemies" modifier off are not tested in game. The temporary `[Tiers] sent out:` log is still in main.lua.

**History:**
- User request: per enemy type, choose how many are mini-bosses (exact numbers AND percentage mode).
- Game data: arena mini-boss scenarios exist for Grunt, Flashkick, BigGuy, Bodyguard, Firedisciple
  (`DB/AI/Archetypes/<Type>/_Arena/Generic/<Type>_Scenario_ArenaMiniboss` + `..._ArchetypeDB_ArenaMiniboss`). **Servant has none.**
  Each type also has ArenaBase / ArenaAdv. The Dancefloor CHAL04 bank has no mini-boss rows.
- Waves count enemies per `EAIArchetype` slot only (`FAIWaveBucketDescription` has no variant field), so each mini-boss needs its
  own slot: only the 5 boss slots 7-11 are free.
- **The SuperGrunt (Last Man in Yang's slot 11) NEVER worked (the user), and is scrapped for now.** Root cause found (MaskResearch
  log): every wave spawner has `m_iArchetypesMask` = a bit per EAIArchetype (`1 << value`). BP default 126 (types 1-6); 50 of our
  60 spawners have 110 (no BigGuy), 10 have 126. **No spawner accepts slots 7-11**, so a borrowed slot can never spawn.
  Fix for mini-bosses: in build.py, give each spawner the slot bit of every type it already accepts.
- Plan: slots Grunt->Fajar 7, Flashkick->Sean 8, BigGuy->Kuroki 9, Bodyguard->Fengjie 10, Firedisciple->Yang 11; bank rows =
  copies of the type's row with the ArenaMiniboss scenario; wave buckets per slot; Lua splits each type into regular + mini-boss.
- **The user now wants Adv AND Miniboss tiers** (10 combinations, only 5 slots), so the slot plan above is the fallback. Preferred: our
  **own spawner** (the mod spawns enemies itself; also the base for a fully custom arena later).
- Variant picks (`[PickResearch]`, 57 Grunt spawns): a run used only 5 of the 19 Grunt bank entries, about evenly (11/11/12/11/12);
  an earlier run used a different 5. So tiers can't be mixed into the normal bank rows.
- F5 spawn test 1 (12-18 17:07) FAILED: `BPF_SetSpawningClass` + `BPF_SetPhaseScenario` + `BPF_WantsSpawn` on a free WAVE spawner does
  nothing. TailCoop's notes say why: wave spawners only answer their director; PLACED spawners (`BP_AISpawner_C`, 9 in our layout)
  do answer, and their enemies fight. Test 2 (12-19, placed spawner `C4_P`, moved to the player, `m_PhaseScenario` set directly)
  FAILED too: the scenario stuck, but `BPF_WantsSpawn` returned nil and nothing spawned (4 logged presses).
  Test 3 (12-19 11:02) FAILED too: WantsSpawn on an untouched spawner, AskForRespawn, and the situation's own
  `BPF_SpawnSituation(3, pawn, true, true)` all ran without errors and spawned nothing (cause unknown). **Own spawner is parked.**
- **Back to slots (waves count exactly per slot). ROOT CAUSE of the missing Super Grunt (12-19):** the arena bank is a
  `CompositeDataTable`; the game REBUILDS it from its 4 `ParentTables` at load, so a row that's only in the bank itself is dropped
  (live: 13 rows, `CL_SuperGrunt` missing). The spawner masks also refused slot 11, but allowing it (all 60) didn't help on its own.
- **Super Grunt REMOVED (user decision)** from build.py, the pak, main.lua and both windows.
- **New pak (12-19):** our own parent table `Bank_CustomLevel_Tiers` (plain DataTable) with rows `CL_<Type>_Mini` / `CL_<Type>_Adv` for
  Grunt, Flashkick, BigGuy, Bodyguard, Firedisciple; Mini rows default to slots 7-11, Adv rows to None. Wave buckets for 7-11
  (0 = off); all wave spawners accept 7-11 (mask | 0xF80). Files read back OK.
  **In-game result (12-19 11:21): ✅ WORKS.** Grunt 1 + slots 7 and 8 gave a normal Grunt, a mini-boss Grunt (the user: "one stronger")
  and a mini-boss Flashkick. So slot 8 used the PAK's default row: Lua did write the new slots (read back 8 and 0), but the bank is a
  soft reference, only loaded with the arena, and the write came after the run had started = after the game picked its characters.
  A pause-menu restart loads a FRESH bank too (12-19 11:22 and 11:24: slots back at the pak's defaults, Flashkick again).
- **Fix (12-19, ✅ WORKS in game: Adv + mini-boss Grunt on the first start, slots written in the menus):** the challenge class `CustomLevel_Wave_C` got its own variable `m_CLTierTable`
  (FObjectProperty added in build.py) that points at `Bank_CustomLevel_Tiers`, so that table is loaded with the challenge (also in the
  menus) and stays loaded. Lua writes the slots THERE; every fresh bank is rebuilt from its parents and should copy them.
  Cost to check: the tier table pulls in about 20 character blueprints at game start (start time / memory).
  If the game doesn't start: put `work\CustomLevel_P.pak.bak_tiers2` back (tiers work there, slots fixed to the mini-bosses).
- Likely the "only 5 of 19 entries per run" rule: `UArenaSettings.m_iMaxNumberOfDifferentCharacterBP` (value not read yet).
- Lua can read bank rows: `table:GetRowNames()`, `table:FindRow(name).m_eAIArchetype` (writing a different value works too).
  `DataTableFunctionLibrary:GetDataTableRowNames` returns nothing in this build.
- **Settings (12-19, ✅ in game: exact mode, Infinite, 5 mini-boss Grunts and nothing else; 11:43: all 5 slots at once = Flashkick Adv, BigGuy Adv + Mini, Bodyguard Mini, Firedisciple Mini, one each per the log. The user: the two BigGuys seemed identical (both tiers use the same 3 character models; explained below: the "Stronger enemies" modifier was on). Not tested in game: percent mode, fixed counts, Adv Bodyguard / Firedisciple):** Adv and Mini-boss boxes per type (not the Servant) in both
  windows. customlevel.lua: percent mode `AdvPct` / `MiniPct` = % of that type (the rest regular, shown as "65% regular"); exact mode =
  three independent numbers: `Exact` = REGULAR ones, `AdvNum`, `MiniNum` (the user chose this over "stronger ones out of a total": nothing
  to add up, no rewriting). The windows refuse more than 5 tiers at once. Lua: `clPlan` (keys `Grunt_Adv`...),
  `clApply` gives each tier in use a slot 7-11, `clWriteTierSlots` writes them into the tier table. Tiers use their type's weapon rules.
  BigGuy tiers are kept off the spawn points without BigGuys (mask bit 4), at the start of each run.
- TEMPORARY `[Tiers] sent out:` log in main.lua: remove once confirmed. Mask / pick / F5 research code is removed.
- **BigGuy tiers (files, 12-19):** health / structure: Base 210 / 250, ArenaAdv 330 / 390, Mini-boss 440 / 520 (Base and Adv also inherit
  multipliers x1.1 / x1.3). No phase transitions. Each scenario names a `m_StrongerPhaseArchetype` (Base -> Adv -> Mini-boss -> none) and a
  weaker one: probably what the "Stronger enemies" modifier (`BP_StrongerArchetype`) switches to. The user's test: Adv and mini-boss
  BigGuys have the same health and both look like mini-bosses, although the log shows one of each sent out. Explained: the user had that
  modifier ON. (Not re-tested with it off.)
- The user confirmed: Adv and mini-boss enemies can carry weapons (they stopped the file check); tiers keep their type's weapon rules.
- What this opens up (the user asked): our own parent table can hold ANY of the game's characters + scenarios (other maps, bosses: untested).
  Limits: 11 kinds at once (6 types + 5 boss slots), and waves still do the spawning at the map's spawn points.
- Backups: `work\build.py.bak_tiers`, `work\build.sh.bak_tiers`, `work\CustomLevel_P.pak.bak_tiers` (the previous installed pak).
- The placed spawners carry their own tier: `m_SpawnParams.m_PhaseScenarios` (3 entries). `C4_P_1` is a Flashkick with
  `FlashKick_Scenario_ArenaAdv`, so the opening fight already contains an Adv enemy.
- `LoadAsset` fails in this UE4SS build ("asset_registry was nullptr"): Adv / Miniboss scenarios must be loaded via the pak's bank.
- Hotkeys: F10 belongs to the ConsoleEnabler mod (opens the console). The mod uses F6 (window), F7 and F8; the F5 spawn test is removed.

## 13. Status 2026-12-25 and next steps (READ THIS FIRST)
- **v1.4.0 = current** (GitHub tag + release with the pak; local snapshot `releases\v1.4.0\`). What's in it: section 0. The public repo is
  https://github.com/GalElhiani/infiniteArena; a release = commit + tag + GitHub release with `CustomLevel_P.pak` attached (never the `.sig`).
- Keep as is: 60 spawners + 0.75 s stagger, idle extras accepted.
- **Not tested in game yet:** the open points in section 0 (v1.4.0) and at the top of section 12b.
- **Next, the user picks:** Phase 3c Randomizer (small), more maps (section 17), or the in-game UI (big).
- **On hold (the user): Phase 3d Scoring + medals** until there's a finished product (README + section 15). When it resumes: (1) ask which
  challenge shows the style score in the HUD and copy its setup; (2) get the medal/profile answers (README Phase 3d); (3) fix the
  overlay's purple shape before using it again.
- Keep dead enemies = the impostor fade-time method (section 14, v15). The old `m_bCanUnspawnCharacter` method is still in main.lua,
  switched off (`CL_KEEP_MODE = "impostor"`). Never switch it back on: it CAUSES the ghosts.
- Leftover research code in main.lua (harmless; can be removed in a cleanup): the `[Engage]` and `[Corpses]` logs at load, the
  `keepbodies_trace.txt` writes (inside the switched-off loop), and the BPF_IsDown logging.
- Workflow notes: the pak can only be installed while Sifu is CLOSED. Run a background watcher that copies `work/out/CustomLevel_P.pak`
  + the .sig into `~mods` the moment the game closes (see the earlier sessions' command), and verify with `cmp`.
  Lua changes hot-reload; check UE4SS.log for "Loaded." and no "Error loading". Use the Edit tool for main.lua (never heredocs:
  backslashes get eaten).

## 14. "Keep dead enemies" checkbox (2026-11-27, ✅ SOLVED in v15 = release v1.2.0; history below)
- In Sifu, dead enemies aren't deleted: the character is unspawned and goes back to the pool for reuse.
- Switch: `UCharacterHealthComponent.m_bCanUnspawnCharacter` (bool). Other related things: `AISituationActor.m_bDespawnEnabled`,
  `UArenaSettings.m_fAIDespawnDistance` / `m_fAIDespawnDelayWhileNotRendered` (hardpoint-mode despawn), `UDespawnComponent` (no properties).
- Lua (a 1 s loop, only in a Custom Level run with `KeepBodies = true`): `FindAllOf("CharacterHealthComponent")`, skip the
  player's (outer == `PlayerController.Pawn`), and set `m_bCanUnspawnCharacter = false`. It only WRITES a bool; it never reads
  character pointers (that crashed before). Changed components are remembered and set back to true when the box is unticked.
- With KeepBodies, the pool cap is raised to at least 40 (`CL_KEEP_BODIES_POOL`), because kept bodies never return to the pool.
  Risks: long infinite runs could still drain a pool (spawns stop); a spawner may wait until its own AI is unspawned (one AI per
  spawner), which could block respawns. The status line shows "Dead enemies STAY".
- Window: "OTHER" section, checkbox "Keep dead enemies (bodies stay in the level)" -> `KeepBodies` in customlevel.lua.
- **Test 1 (01:00): bodies still vanished.** Cause: the loop needed `clCustomRun`, which is only set by the Arenas-menu focus. The mod
  reloaded mid-run and the user restarted from the pause menu, so it stayed false. Fix: `clIsCustomRun()` checks whether the live
  `AIWaveRefillDirector`'s full name (the one at `lastDirAddr`) contains `Arena_TheDanceFloor_CustomLevel`, cached per director.
  Right after the fix: "switched off unspawn on 149 enemies" (all pooled characters). Whether the bodies then STAY = test 2.
- **Test 2 (screenshot 01:2x): bodies STAY ✅, but a bug: "ghost" enemies** stood in idle poses, facing away, with no collision
  (the player walks through them). Cause (likely): v1 set `m_bCanUnspawnCharacter = false` on ALL 149 characters, including the
  spare POOLED ones (hidden, waiting for reuse). They got stuck visible but inactive.
- **v2:** a 250 ms loop tracks each component's `m_fHealth`. Only when one seen ALIVE (> 0) drops to <= 0 is the flag set to false
  (log "[KeepBodies] kept N body(s)"). Pooled spares are never touched. The ghosts of the old run stay until the run restarts.
- **Test 3 (11:49), v2 + BodyTrack research:** the ghosts are the KEPT BODIES themselves; they stand where they died (user confirmed).
  Tracker (health component, every 250 ms): death -> `m_eDownState` 5 (DeathWaitingRespawn), body lying; **at about 5 s -> 7
  (DeathNoRespawn)**; hp stays 0, lives 0. One body showed 9 (None), maybe a takedown. Theory: at the 5 -> 7 switch, the game's
  clear-away routine resets the pose to standing and then hides the body; our flag only blocks the hide = a standing ghost.
  Next: log `m_iTimeRespawnNoDown` (int64, a possible deadline for 5 -> 7) and try holding the state at 5.
- **Test 4 (11:53): `m_iTimeRespawnNoDown` = the TIME OF DEATH** in FDateTime ticks (100 ns; two deaths 3.52 s apart differ by
  35,240,000). The 5 -> 7 switch happens when it's 5 s old.
- **v3:** every 250 ms, each kept body still in state 5 gets `m_iTimeRespawnNoDown` = "now" + 1 s, so it never reaches 7 or the
  clear-away. "Now" = the first kept body's death ticks (reference) + `os.time()` seconds since. BodyTrack now follows a body for 30 s.
- **Test 5 (11:55): v3 WORKS: bodies stay ✅.** But **2 crashes** (11:51:16 with v2 + tracker, 11:55:34 with v3), both
  `EXCEPTION_ACCESS_VIOLATION` reading a tiny address (0xa / 0x23), with the call stack all in UE4SS. The UE4SS log is overwritten
  at the next start, so there's no log of the moment.
  Likely cause: the loop KEPT Lua references to health components between ticks (`clChangedHealth`, `clTrack`) and used them after
  the game destroyed those characters (around a run restart / level change, before `lastDirAddr` updated).
- **v4 (written while the game was closed, not yet hot-reload checked):** NO object is kept between ticks. The tables hold addresses only
  (`clSeenAlive`, `clKeptAddr`), every tick uses a fresh `FindAllOf("CharacterHealthComponent")`, and it skips + clears everything
  unless the director at `lastDirAddr` is alive (`clDirectorAlive()`). Everything resets on a director change. The BodyTrack research
  logging was removed. **Rule: never keep UObject references across ticks in this mod; keep addresses and re-find.**
- **Test 6 (v4, 12:00): no crashes ✅**, but ghosts came back. Summary logging (every 5 s, kept bodies by down state): state-5
  bodies are held at 5 correctly, BUT some deaths go to **state 9 (None)** right away (within 0.25 s, or within about 3 s). These are
  probably a second death path where the game resets the character immediately, so it stands up = a ghost.
  Note: a mod hot reload forgets the kept bodies (they become ghosts), so restart the run after any reload.
- **v5:** log the first state of every death ("[KeepBodies] death: first state N"). A kept body that reaches state 9 gets
  `m_bCanUnspawnCharacter = true` again and is released, hoping the game then finishes removing it (it vanishes instead of becoming
  a ghost). Unverified whether the game retries the removal.
- **Test 7 (12:06):** 16 deaths: 13 went to state 5 (held, lying ✅), 3 went straight to **9**. The user saw **about 3 ghosts, the rest
  lying**, so the ghosts = the state-9 deaths. Releasing the flag (v5) did NOT make the game remove them.
- **v6:** on state 9, the owner actor (`h:GetOuter()`) gets `SetActorHiddenInGame(true)`, so it vanishes like normal Sifu. The other
  bodies stay. Logged "...: hidden" / "hide failed".
- **Test 8 (12:10):** 6 deaths, all state 5, all held. The ghost the user saw was most likely LEFT OVER: a mod reload at 12:09:39
  forgot 15 held bodies, and a pause-menu restart doesn't recreate pooled characters, so orphans carry over.
- **v7 orphan sweep:** any dead component (hp <= 0, never tracked) with `m_bCanUnspawnCharacter == false` is ADOPTED if it's in state 5
  (keeps being held), or HIDDEN (`SetActorHiddenInGame(true)`) + released if it's in state 7/9. This makes hot reloads safe.
  Right after the reload it adopted the 6 bodies of the current run (they were lying) ✅.
- **v8:** no orphan state-7/9 body was found, so the leftover ghost had its HEALTH RESET (> 0). New rule: any component with hp > 0,
  `m_bCanUnspawnCharacter == false`, not tracked and not the player = a ghost -> released + `SetActorHiddenInGame(true)`. Live enemies
  always have the flag on (149/149 in test 1). Right after the reload it hid the ghosts in the user's running game (count in the log).
  Risk: if some live enemy legitimately has the flag off, it would vanish (none seen so far).
- **Crash 12:23:00 (v8, same session as the 12:12 hot reload; Sifu was not restarted):** `EXCEPTION_ACCESS_VIOLATION` reading 0x20,
  call stack all UE4SS, on the GameThread. The log was quiet: no kills from 12:12:07 to the crash, and 18 kept bodies held in state 5 the whole time
  (summary at 12:22:57). So it was NOT during a death. Suspect: a level transition (restart / quit to the menu) while the loop runs.
  Asked the user what they were doing at that moment.
- The user: at the 12:23 crash they were **idle, away from the computer** (a run with 18 held bodies, nothing happening).
- **v9:** the keep-bodies loop runs every **1 s** instead of 250 ms (the death time is set to now + 2 s). A crash trace file,
  `Mods\InfiniteArena\keepbodies_trace.txt`, holds the last step reached ("start" / "FindAllOf health" / "scan N components" /
  "end (idle between checks)"). After a crash: if it says "end", the crash was NOT in this loop.
- **Test 9 (18:09, FRESH game start, v9):** the first kill became a ghost. 32 kills, ALL first state 5, all held at 5, no state 9.
  The screenshot shows lots of bodies lying ✅. BUT at the run start the v8 rule "hid" **35 characters** ("ghost with reset health")
  on a fresh game, so the game itself keeps `m_bCanUnspawnCharacter = false` on some live/pooled characters. **v8's rule was wrong**:
  it hid real characters and flipped their flag. Likely that is what made the ghost.
- **v10:** removed the v8 rule AND the v7 orphan sweep. Only bodies we SAW die (hp > 0 -> <= 0) are ever touched. Hot reloads
  lose held bodies again (dev-only issue: restart the run after a reload). Needs a full Sifu restart to test cleanly (characters
  touched by v8 stay in the pool).
- **Test 10 (18:16, same session as v8, not clean):** BPF_IsDown / BPF_IsGetUpDone (bool UFunctions work) were FALSE for every death,
  ghost or not, so no use. Every death = first state 5, held at 5. 2 of the first 3 standing kills became ghosts, so it doesn't depend on
  "killed on the floor".
- **Test 11 (clean Sifu start, 18:2x):** still about 2 ghosts in 10 kills. (A UE4SS startup crash happened once before the run,
  3 s after "Event loop start", before our loops ran. It looks like a UE4SS race.)
- **v11:** theory: the death ANIMATION blends back to idle for some deaths (no ragdoll), and normally the unspawn hides that.
  3 s after a death, the body's skeletal mesh (`ACharacter.Mesh`) gets `SetComponentTickEnabled(false)` = the pose freezes. It's
  unfrozen when the character comes alive again or the box is unticked. Log "[KeepBodies] body pose frozen: ok/failed".
- **Test 12 (v11):** MORE ghosts, standing up "right away". Freezing the mesh locked them standing. Freeze switched OFF (`CL_FREEZE = false`).
  The user agrees the cause is the animation. New theory: the 1 s loop flips the flag up to 1 s late; by then the game has already
  started its removal (pose reset) = ghost. (With 250 ms in test 7 there were fewer ghosts.)
- **v12:** pre-hook `/Script/Sifu.CharacterHealthComponent:OnDownStateChanged(comp, state)`: on state 4/5/7 for a non-player
  component in a Custom Level run, the flag is set false immediately. Logs the first 30 "hook: down state -> N" + "hook: kept a body...".
  The loop stays as a fallback plus the timestamp refresh.
- v12's hook FAILED: `CharacterHealthComponent:OnDownStateChanged` is only a multicast delegate (the header dump shows it next to the
  property); RegisterHook says "no UFunction". **v12b:** the existing kill hook `AIWaveRefillDirector:OnAIDownDetected` calls
  `clOnKill()` right away: a fresh FindAllOf of health components; seen alive + hp <= 0 + flag on + not the player -> flag off + kept.
  Logs "kill hook: kept a body at the kill (state N)" or "no new dead body found yet".
- **ROOT CAUSE FOUND (test 13, 18:3x):** a dead enemy is replaced by an **impostor** (`ASCCharacterImpostor`, SCCore): a lying,
  moaning body copy. `USCCoreSettings` (`/Script/SCCore.Default__SCCoreSettings`): `m_fDelayBeforeImpostorCopyPose` 3.0,
  `m_fDelayBeforeShowImpostor` 4.0, `m_fMaxAICharacterCorpseTimeout` 5.0 (= the 5 s 5->7 switch), `m_iMaxAICharacterCorpse` 99,
  `m_iMaxAIImpostors` 99. **Blocking `m_bCanUnspawnCharacter` (v1-v12) was the BUG**: the real character stayed and reset to idle
  = the ghost. The user saw "only one stayed down with pain animations" = the impostor.
- **v13 (no blocking, CL_KEEP_MODE = "impostor"): no ghosts ✅**, but bodies still vanish. Counting impostors: 124-132 exist, ONLY
  ~10 SHOWN, the rest hidden (bHidden). So the game keeps them all but shows about 10 (a display limit; `BPE_OnHideDueToDisplayLimit`
  exists; the limit value wasn't found in the dump).
- **v14:** 1 s loop: every impostor seen shown in this run is `BPF_Show()`n again when it becomes hidden. Log "[KeepBodies] bodies kept: N
  (impostors, unused, re-shown so far)" every 5 s. The old flag code is still in main.lua but gated off (`CL_KEEP_MODE ~= "flag"`).
- **Test 14 (v14):** no ghosts, no flicker, but the bodies still vanish. "Re-shown" climbed about 14/s, so the game re-hides them at once.
  `BP_AICharacterImpostor_C` (CXXHeaderDump): `ImpostorFadeTime` (float, **original 2.0**), `TriggerFade`, `BPE_OnHideDueToDisplayLimit`,
  `OnImpostorHidden`: on the display limit, the body FADES (material) and is then hidden.
- **v15:** every impostor's `ImpostorFadeTime` = 1,000,000 (pooled ones too: set on all 137 at once). It goes back to the original
  (2.0) when the box is unticked or in a non-Custom-Level run. Bodies that already faded before v15 stay gone (new kills only).
- **Test 15 (v15): the user: "works perfectly"**: the bodies stay, no ghosts. Released as **v1.2.0** (`releases\v1.2.0\`).

## 15. Scoring research (Phase 3d, 2026-11-28)
- The user's design: show Style points, Survival time and Kills side by side (no total). The run ends when the player is OUT OF LIVES.
- Candidates from the dump: `UStatsComponent:BPF_GetGlobalXP()` (number return), `BPF_AddGlobalXP(instigator, xp, notify)`;
  XP values in `UCharacterProgressionDB` (per hit / parry / dodge ...) and `UStatsDB` (killing blow ratio, assist ratio);
  `UArchetypeAsset.m_iXPBonus`. The arena objective has its own `m_iScore` + `OnPlayerTakeDownEnemyStarted/Ended` +
  `OnPlayerDownStateChanged` functions (maybe hookable).
- A research loop in main.lua (2 s, Custom Level run only, read-only) logs "[Score] player XP=.. hp=.. downState=.. lives=.. kills=.."
  when something changes. `clPawnAddr` is now set by this loop (the old flag loop that used to set it is switched off).
- **Research test 1 (00:15):** `BPF_GetGlobalXP` = **0 the whole run** (11 kills): arenas give no global XP. `m_iLifeStock` = 0.
  At the player's death: hp 0, `m_eDownState` 0 (Down), and **the arena ended at the FIRST death** (back in the menu 6 s later).
  So in arenas there is one life; "out of lives" = the first death unless the mod adds a lives system.
- **Research 2:** hooks on `StatsComponent:BPF_AddPendingAttackXP / BPF_AddAttackXP / BPF_AddGlobalXP` (native, registered OK) log
  their first 40 calls with params, to see whether per-attack XP still runs in arenas.
- **Research 2 result (00:20):** none of the StatsComponent XP functions were called in an arena run (0 calls). XP is not the way.
- **FOUND: `UPlayerScoringComponent`** (on the player) = Sifu's own style scoring (arena score challenges): score per action / kill /
  defense / archetype, diminishing returns, multiplier "floors", efficiency, inactivity and on-hit penalties. Functions:
  `BPF_GetCurrentScore()`, `BPF_GetCurrentEfficiency()`, `BPF_SetScoringActive(bool)`, `BPF_ResetScoringValues()`,
  `BPF_ComputeHighScore(...)`. **Research 3:** the loop calls `BPF_SetScoringActive(true)` once per Custom Level run and logs
  "style score=.. efficiency=..".
- **Research 3 result (00:23):** style score stayed **0.0** (efficiency 0.0) even after `BPF_SetScoringActive(true)`. Probably needs
  the score challenge's setup (BPF_InitializeFromDB / callbacks bound by the score objective). Still open.
- **Built (00:25): timer + kills on the overlay.** A 1 s "run tracker" loop (replaced the research loop) keeps the global `clRun`
  {time, kills, style, active}: time = game time (`GameStateBase.ReplicatedWorldTimeSeconds`; `GameplayStatics:GetTimeSeconds` gave 0)
  counted only while the player's hp > 0; kills = `state.kills`; style = BPF_GetCurrentScore when > 0, else "-".
  status.txt gets `runTime / runKills / runStyle / runLive`; overlay.ps1 shows "Time m:ss   Kills N   Style X" (live) or
  "Last run: ..." (frozen). Backup before this: `SifuMod\main.lua.bak_v120plus`.
- **Crash (2026-11-28 about 00:26):** the log stops at 00:25:56 (right after a hot reload + "settings applied"); no new crash report
  folder was written (the newest, 2026-11-27 19:35, is an older unseen crash: UE4SS stack, reading 0xffffffffffffffff). Suspects:
  the new run tracker's UFunction calls (`GameplayStatics:GetTimeSeconds(pc)` on the CDO, `BPF_GetCurrentScore` /
  `BPF_SetScoringActive` on the player's scoring component while the player was dead). Fix: GetTimeSeconds removed (GameState
  property only); scoring calls only while the player is alive. Also added: Custom Level objective `m_bUseChrono = true` (test the
  game's own HUD timer), logged at apply.
- **2026-11-28 end of session:** the user confirmed **the game's own timer shows** in Custom Level (`m_bUseChrono`). The style
  score is still 0. The user saw the overlay as a "purple" shape (the Magenta TransparencyKey background showing); it was closed
  (overlay_stop + Stop-Process). Medal/profile design discussed (README Phase 3d), with the user's answers pending.

## 16. Bosses (Phase 5, 2026-12-24/25, ✅ released in v1.4.0; research first, then the build)
- The user's goal: a boss mode (tab) in the settings window: pick any of the 5 bosses + how many of each (all at once, or e.g. 12 Yangs).
- **Arena versions exist for all 5** (`Blueprints/AI/Bosses/<Boss>/BP_<Boss>_Arena` and `BP_<Boss>_Arena_NoPhase`; `Fengjie` = Jinfeng):
  - `_Arena` + `<Boss>_Scenario_Arena` (`DB/AI/Archetypes/<Boss>/_Arena/`) = the 2-phase fight (Red Room 10).
  - `_Arena_NoPhase` + `_Arena/Specific/RedRoom08/<Boss>_Scenario_Arena_RedRoom08` = one phase, for all 5. (Other one-phase scenarios:
    Fajar `_Arena_P1` / Hangar08, Sean DanceFloor09 / Pit06, Kuroki SnowGarden06, Yang Rooftop07.)
  - Every arena scenario has no level sequence (no cutscene); phase changes and deaths are sync-attack animations.
  - There's also `BP_Sifu_Arena` + `Sifu_Scenario_Arena_Wuguan06` (2 phases): a possible 6th.
- **The game itself puts bosses in one fight:** Red Room 8 = Kuroki + Fengjie, then Yang, then Sean + Fajar. Red Room 10 = one boss every 5th wave.
- It always uses PLACED spawners (`BP_AISpawner_C` / `_Fajar_C` / `_Fengjie_C`) in a normal `BP_AiSituation_C`. No challenge has a boss in a wave
  bucket (all 121 checked). So bosses from WAVE spawners = unproven, but that's how our Adv / mini-bosses work (own bank row + slot 7-11).
- Row data (`FAICharacterSpawnParams`) as the game fills it: class, scenario (x3), and `m_CustomImpostorName` (dead body copy; Fajar has none):
  `Impostor_BossH2_BP_Sean_Phase01_C_0`, `Impostor_BossH3_BP_Kuroki_Base_C_0`, `Impostor_BossH4_BP_Fengjie_Base_C_0`,
  `Impostor_BossH5_BP_Yang_Base_C_0`. Red Room 8's Kuroki also has `m_carriedWeapon = BP_KurokiTriStaff_C`.
- Watch out: Fengjie uses her own situation (`BP_AISituation_Fengjie_Arena`) that puts a `BP_FengjieWaypointContainer` from the level into her
  AI (key `FengjieWaypoint`); from a wave spawner she won't get it (effect unknown). Yang has an `ArenaWaypoint` check.
  Memory: pools are pre-created per bank row x pool cap, and "keep dead enemies" raises the cap to 40.
- Limit: 5 slots (7-11), one per boss, SHARED with the Adv / mini-boss kinds.
- Files: `work\survey\bosses\` (assets) + `bosses_json\`, summaries `boss_layouts.txt`, `b5.txt`.
- Prior art: a Nexus mod (sifu/mods/264) has a hotkey that spawns bosses with their arena archetype (search summary only; the page refuses bots).
- **Boss test build (2026-12-25; ✅ one full Yang WORKS in game: both phases, the arena ended when Yang was beaten):** the tier table has 10 more rows, `CL_<Boss>_Full` (2 phases) and `CL_<Boss>_Single`
  (one phase), slot None until Lua gives them one. Settings in customlevel.lua: `BossMode`, `Bosses = {Fajar, Sean, Kuroki, Fengjie, Yang}`,
  `BossStyle` ("full" / "single"), `BossJoin` (the user wants regular enemies to be able to join in). Bosses take slots first, tiers get what's left;
  bosses all fight at once, on top of the regular "at once". Lua: `clAddBosses`. The windows have a "Bosses" tab for them (below).
  - With bosses, "keep dead enemies" doesn't raise the pool cap to 40 (the cap counts per bank row).
  - After a hot reload `[PoolCap] original` reads the already changed value (40 instead of 10): restart Sifu for a clean test.
  - build.sh now stops if a file wasn't converted: UAssetGUI fails without an error code. The cause here: a name ending in `_0` must be in the
    NameMap WITHOUT the `_0`.
  - Undo: `work\CustomLevel_P.pak.bak_bosses`, `work\build.py.bak_bosses`, `main.lua.bak_bosses`; the user's own settings before the test:
    `customlevel.lua.bak_bosstest` (written when the pak is installed).
- **Health bar at the top of the screen (the user noticed) -> above the boss:** `DisplayStandardLifeGauge = True` in the boss's archetype data
  (class `BP_BossArchetypeDB_C`; it also has `HideBossUI`). The plain `<Boss>_Scenario_Arena` set doesn't have it; every arena-specific set does.
  So the `_Full` rows now use `_Arena/Specific/RedRoom10/<Boss>_Scenario_Arena_RedRoom10` (same 2 phases and health, plus `IsMinibossArchetype`
  and small reaction tweaks). Built, not seen in game yet. Undo: `work\CustomLevel_P.pak.bak_topbar`.
- `BPF_HasSpawnedAI()` stays false on wave spawn points, so the `[Tiers] sent out / alive now` log now goes by the spawn point's own scenario
  (set when the wave gives it an enemy). It misses the same kind coming again from the same spawn point.
- **"Bosses" tab (2026-12-25, both windows; checked with driven test copies, both write identical files; not used in game yet):** "BOSS MODE"
  checkbox (choosing a boss ticks it), a number per boss (max 60 in total = the club's spawn points), Full fight / One phase, Infinite (the SAME setting
  as on the Enemies tab), "Join in" = the regular enemies as set on the Enemies tab. Apply refuses more than 5 kinds (bosses + Adv + mini-boss)
  and boss mode without a boss. On screen Fengjie = "Jinfeng".
- Not tested in game yet: several bosses, one-phase bosses, "Join in", bosses with Infinite.
- **All 5 full bosses at once, first run (2026-12-25 09:48):** the wave sent out all 5: Sean, Fajar and Yang at the entrance (12-15 s into the run),
  Kuroki and Jinfeng at BackdoorB, about 34 m further away (15 and 17 s). The player died at about 31 s and saw only the first three, so Kuroki
  and Jinfeng are NOT confirmed yet: test them alone.
- **2026-12-25, the user: all 5 bosses together "works i think".** They find the club too cluttered for 1v5 bosses and want another map (Phase 4).
  Map check from the files (wave spawn points, area they cover): Dancefloor 12, 52 x 35 m on 2 floors; Snow Garden CHAL04 11, 31 x 39 m, all in its
  own layout like our Dancefloor one (has 1 placed opening fight to switch off); The Pit CHAL04 11, 14 x 15 m, flat, no placed fights, but the
  spawn points are in the map's shared LD level; Rooftop CHAL03 4 + 8, 13 x 16 m, 1 placed fight; Wuguan CHAL01A only 3; Red Room CHAL09 11 + 14.
  (The area of the spawn points isn't the size of the floor.)

## 17. Choosing the map (Phase 4, 2026-12-25, ✅ released in v1.4.0; the user confirmed The Rain and the later enemy start)
- **The user's design: ONE Custom Level slot (slot 1 of card Arena.Batch.16), the map is chosen in the settings window.** Slots 2-5 stay the game's own.
  Snow Garden was built first (slot 2): it loaded, all 5 bosses came, but the user doesn't like the map -> removed (undo: `*.bak_snow`).
- **How switching works (✅ proven in game with Snow Garden):** the menu's list `m_ArenaBatches[16].m_ChallengesList[1]` can be written from Lua while the game
  runs, and the game then starts that challenge. The list exists twice: `Default__BP_ArenaSettings_C` and the live copy (FindAllOf `BP_ArenaSettings_C`);
  we write both (which one counts isn't known). The menu kept showing the old NAME, so every map has the title "Custom Level".
- Lua `clMap` (main.lua): setting `Map = "club"` / `"rain"`; writes only when no arena is loaded or loading (start of the session, or while a challenge is
  focused in the Arenas menu); a change during a run waits until then. Never touches a slot that isn't ours.
- Both windows: "MAP" list above the tabs. New map = an entry in build.py `MAPS`, build.sh's list, `CL_CHALLENGES` + `clMap.all`, and both windows' map list.
- **build.py: `MAPS`, one entry per map.** Maps that aren't in the menu get loaded because the club's challenge class has a variable pointing at their
  class (`m_CLMapRain`, same trick as `m_CLTierTable`). The club's map files came out identical to before.
- **The Rain:** challenge `CustomLevel_Rain` from `TheRain_CHAL01_Wave` (its wave 2), layout copy of CHAL01, player start CHAL01.
  - Its 18 wave spawn points are in the shared `Arena_TheRain_lD` level: `copy_spawners()` copies them into our layout (18 x 4 = 72), the shared level stays untouched.
  - **Rain layouts start their placed fights from the level SCRIPT** (bSpawnAtBeginPlay isn't set).
  - **When the enemies come (every map needs this):** a layout's waves wait until its script calls `BPF_SetRefillEnabled`. Its parameter is
    `_bRequestImmediateRefill` = "send them right away", NOT on/off. First Rain build called it at BeginPlay -> the bosses came during the camera intro
    (the user's report). Now: "player gets control" (`OnGiveInitialControlToPlayer`) -> wait `start_delay` (2 s, in build.py `MAPS`) -> waves on.
    The club does it by itself: the player walks into a trigger box, 2 s later the waves start.
  - Script edits = changing entry numbers / constants of the same size only (positions are byte offsets; compute them before jumping somewhere new).
  - Enemies: the Snow Garden's bank (Mafia + Hipsters, all 6 types) + our tier table. CHAL01's few weapons / props on the ground stay.
- Undo: `work\CustomLevel_P.pak.bak_start` + `work\build.py.bak_start` (The Rain, enemies too early), `work\CustomLevel_P.pak.bak_snow` (club + Snow Garden), `.bak_topbar` (club only), `work\build.py.bak_snow` / `.bak_onemap`, `work\build.sh.bak_snow` /
  `.bak_onemap`, `main.lua.bak_mapswitch` / `.bak_onemap`.
