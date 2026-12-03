-- InfiniteArena config
-- Edit the values and save: the mod re-reads this file within 2 seconds (no restart needed).
-- Wave changes take effect when the next arena run starts.

return {
    -- Master switch for the mod.
    Enabled = true,

    -- Freeze the arena timer (chrono) for the whole round.
    FreezeTimer = true,

    -- Enemies:
    --   "infinite"  -> the round never ends by itself (endless round, see Mode).
    --   a number    -> e.g. 50: end the arena once this many enemies are defeated (UNTESTED).
    EnemyCount = "infinite",

    -- Which arena challenge to prepare BEFORE the run starts (so the first run already has the
    -- endless round). Format "<Folder>/<Challenge>". Pick the same challenge in the game's menu.
    Arena = "",  -- "" = don't pre-edit any challenge. The Custom Level card (pak mod) is infinite by itself (counts -1). Old test: "H3_TheRain/TheRain_CHAL01_Wave"

    -- How the arena keeps going:
    --   "longwave" -> the arena's final wave refills endlessly (recommended)
    --   "restart"  -> try to restart the waves after the final one (doesn't work in Sifu yet)
    Mode = "longwave",

    -- Enemies per enemy type in the endless final wave.
    EndlessWaveSize = 9999,

    -- Undo the mod's changes to the arena's wave data when you leave/restart the arena.
    -- false = keep them (they only live in game memory; closing the game resets everything).
    RestoreOnExit = false,

    -- Only for Mode = "restart":
    --   "all"  -> start again from the first wave
    --   "last" -> repeat the last (usually hardest) wave
    LoopMode = "all",

    -- Hotkeys (UE4SS key names). The game window must be focused.
    DumpKey   = "F7",  -- write a list of every actor in the level to actors_dump.txt (in this folder)
    StatusKey = "F8",  -- print the mod's current state to UE4SS.log / console

    -- In-game status text. EXPERIMENTAL and NOT VISIBLE in Sifu (both methods failed, see CLAUDE.md).
    -- For a working status display use the external overlay: Desktop\SifuMod\tools\overlay.bat
    ShowOverlay = true,
    OverlayText = "InfiniteArena Active",
    OverlayX = 20,          -- pixels from the left edge
    OverlayY = 400,         -- pixels from the top edge
    OverlayFontSize = 16,   -- widget method only
    OverlayScale = 1.0,     -- text size multiplier (hud method)

    -- Show short pop-up messages in-game. EXPERIMENTAL: not visible yet and suspected of a crash
    -- (2026-11-25), keep false until fixed. Messages always go to UE4SS.log / the UE4SS console.
    ShowMessages = false,

    -- Extra logging to UE4SS.log (helps while we are still testing).
    Verbose = true,
}
