-- InfiniteArena: endless rounds in Sifu's existing arenas (UE4SS Lua mod)
-- Settings live in ../config.lua (next to the Scripts folder).

local TAG = "[InfiniteArena] "
local function log(msg) print(TAG .. tostring(msg) .. "\n") end

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------
local scriptPath = (debug.getinfo(1, "S").source or ""):gsub("^@", "")
local modDir = scriptPath:match("^(.*)[\\/]Scripts[\\/][^\\/]+$") or "."

local defaults = {
    Enabled = true,
    FreezeTimer = true,
    EnemyCount = "infinite",
    LoopMode = "all",
    Mode = "longwave",
    EndlessWaveSize = 9999,
    RestoreOnExit = true,
    ShowMessages = false,  -- experimental, see config.lua
    ShowOverlay = true,
    OverlayText = "InfiniteArena Active",
    OverlayX = 20,
    OverlayY = 400,
    OverlayFontSize = 16,
    OverlayScale = 1.0,
    OverlayMethod = "hud",   -- "hud" (draw each frame) or "widget" (experimental, didn't show)
    DumpKey = "F7",
    StatusKey = "F8",
    Verbose = true,
}

local function loadConfig()
    local ok, cfg = pcall(dofile, modDir .. "\\config.lua")
    if not ok or type(cfg) ~= "table" then
        log("Could not load config.lua (" .. tostring(cfg) .. ") - using defaults.")
        cfg = {}
    end
    for k, v in pairs(defaults) do
        if cfg[k] == nil then cfg[k] = v end
    end
    if cfg.EnemyCount ~= "infinite" and type(cfg.EnemyCount) ~= "number" then
        log("EnemyCount must be \"infinite\" or a number - using \"infinite\".")
        cfg.EnemyCount = "infinite"
    end
    return cfg
end

local cfg = loadConfig()
local function vlog(msg) if cfg.Verbose then log(msg) end end

log(string.format("Loaded. Enabled=%s Mode=%s EndlessWaveSize=%s FreezeTimer=%s EnemyCount=%s",
    tostring(cfg.Enabled), tostring(cfg.Mode), tostring(cfg.EndlessWaveSize), tostring(cfg.FreezeTimer), tostring(cfg.EnemyCount)))

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
-- Skip only class-default objects themselves (their own name starts with Default__).
-- Arena objectives can live inside a Default__ outer, so don't filter on the full path.
local function isLive(o)
    return o ~= nil and o:IsValid() and not o:GetFName():ToString():find("^Default__")
end

local function findLive(className)
    local all = FindAllOf(className)
    if not all then return nil end
    for _, o in ipairs(all) do
        if isLive(o) then return o end
    end
    return nil
end

---------------------------------------------------------------------------
-- On-screen messages, shown in the HUD's own pop-up
-- (BP_HUD -> BP_NotifWidget: NotifTitle + NotifDescription).
-- Messages are queued and shown one at a time (4 s each) once the in-game HUD (Heads-Up Display) is up.
---------------------------------------------------------------------------
local pendingMsgs = {}
local notifyBroken = false
local VIS_VISIBLE, VIS_COLLAPSED = 0, 1   -- ESlateVisibility values
local SHOW_SECONDS = 4
local nextShowAt = 0
local hideToken = nil

-- Finding the HUD means scanning every TextBlock in the game, which is EXPENSIVE.
-- So: cache the result, and scan at most once every 10 seconds.
local SCAN_INTERVAL = 10
local lastScanAt = -1000
local cachedHud = nil  -- { widget, title, desc }
local loggedScan = false

local function scanHudParts()
    local candidates = 0
    local fallback = nil  -- Sifu's HUD reports IsInViewport=false even in-game, so keep the last match too
    for _, t in ipairs(FindAllOf("TextBlock") or {}) do
        local full = t:GetFullName()
        if full:find("Transient", 1, true) and full:find("%.BP_HUD_C_%d+%.WidgetTree%.BP_NotifWidget%.WidgetTree%.NotifTitle$") then
            local notifWidget = t:GetOuter():GetOuter()     -- TextBlock -> WidgetTree -> BP_NotifWidget
            local hud = notifWidget:GetOuter():GetOuter()   -- BP_NotifWidget -> WidgetTree -> BP_HUD
            local inViewport = false
            pcall(function() inViewport = hud:IsInViewport() end)
            candidates = candidates + 1
            if not loggedScan then log("Messages: HUD candidate " .. hud:GetFullName() .. " inViewport=" .. tostring(inViewport)) end
            local descPath = full:gsub("NotifTitle$", "NotifDescription")
            local parts = { notifWidget, t, StaticFindObject(descPath) }
            if inViewport then loggedScan = true; return parts end
            fallback = parts
        end
    end
    if not loggedScan then log("Messages: HUD scan found " .. candidates .. " candidates; using " .. (fallback and "the last one" or "none")) end
    loggedScan = true
    return fallback
end

local function findHudParts()
    if cachedHud and cachedHud[1]:IsValid() and cachedHud[2]:IsValid() then
        return cachedHud[1], cachedHud[2], cachedHud[3]
    end
    cachedHud = nil
    if os.clock() - lastScanAt < SCAN_INTERVAL then return nil end
    lastScanAt = os.clock()
    cachedHud = scanHudParts()
    if cachedHud then return cachedHud[1], cachedHud[2], cachedHud[3] end
    return nil
end

-- Returns true if shown, false if no in-game HUD is up yet (message stays queued).
local function showHudPopup(text)
    local widget, title, desc = findHudParts()
    if not widget then return false end
    title:SetText(FText("InfiniteArena"))
    if desc and desc:IsValid() then desc:SetText(FText(text)) end

    -- Make the texts AND every parent container up the chain visible (remember originals to restore).
    local changed, seen = {}, {}
    local function reveal(w)
        local depth = 0
        while w and w:IsValid() and depth < 20 do
            local key = w:GetAddress()
            if seen[key] then break end
            seen[key] = true
            table.insert(changed, { w = w, vis = w:GetVisibility(), op = w:GetRenderOpacity() })
            w:SetVisibility(VIS_VISIBLE)
            w:SetRenderOpacity(1.0)
            local ok, parent = pcall(function() return w:GetParent() end)
            if not ok or not parent or not parent:IsValid() then break end
            w = parent
            depth = depth + 1
        end
    end
    reveal(title)
    if desc and desc:IsValid() then reveal(desc) end
    reveal(widget)
    vlog("Messages: shown in HUD pop-up (" .. #changed .. " widgets made visible): " .. text)

    local token = {}
    hideToken = token
    ExecuteInGameThreadWithDelay(SHOW_SECONDS * 1000, function()   -- thread fix 2: game thread only
            if hideToken ~= token then return end  -- a newer message is showing
            for _, c in ipairs(changed) do
                if c.w:IsValid() then c.w:SetVisibility(c.vis); c.w:SetRenderOpacity(c.op) end
            end
    end)
    return true
end

local function notify(text)
    log("[message] " .. text)
    if not cfg.ShowMessages or notifyBroken then return end
    if #pendingMsgs >= 5 then table.remove(pendingMsgs, 1) end
    table.insert(pendingMsgs, text)
end

local function flushMessages()  -- game thread only
    if not cfg.ShowMessages then pendingMsgs = {}; return end
    if notifyBroken or #pendingMsgs == 0 or os.clock() < nextShowAt then return end
    local ok, shown = pcall(showHudPopup, pendingMsgs[1])
    if not ok then
        notifyBroken = true
        log("On-screen messages don't work (" .. tostring(shown) .. "). Messages will only go to the log.")
        pendingMsgs = {}
    elseif shown then
        table.remove(pendingMsgs, 1)
        nextShowAt = os.clock() + SHOW_SECONDS + 0.5
    end
end

---------------------------------------------------------------------------
-- Status overlay: our OWN small widget with a green "InfiniteArena Active" text.
-- UserWidget + WidgetTree + CanvasPanel + TextBlock, created at runtime and added to the viewport.
-- It gets a fixed name under the GameInstance, so after a mod reload we find and reuse it
-- instead of stacking duplicates. Checked every 3 s (cheap: StaticFindObject, no scans).
---------------------------------------------------------------------------
local OVERLAY_NAME = "InfiniteArenaOverlay"      -- name used by the first (raw-built) attempts
local OVERLAY_HOST_CLASS = "BP_Btn_Input_C"      -- small game widget class we borrow as a container
local OVERLAY_TEXT_NAME = "InfiniteArenaText"     -- our TextBlock's name = how we recognise our widget
local overlay = nil          -- { widget, text }
local overlayBroken = false
local lastOverlayCheck = -100
local overlaySearched = false
local createdThisLoad = 0

local function createOverlay(gi)
    local cUserWidget = StaticFindObject("/Script/UMG.UserWidget")
    local cTree       = StaticFindObject("/Script/UMG.WidgetTree")
    local cText       = StaticFindObject("/Script/UMG.TextBlock")
    for _, c in ipairs({ cUserWidget, cTree, cText }) do
        if not c or not c:IsValid() then error("UMG class not found") end
    end
    -- Create it the official way (WidgetBlueprintLibrary.Create = CreateWidget), which runs the
    -- widget's Initialize(). A raw StaticConstructObject widget never really reached the screen.
    -- UserWidget itself is ABSTRACT (can't be created), so borrow a small concrete game widget class
    -- (OVERLAY_HOST_CLASS) and replace its root with our own text before it goes on screen.
    local lib = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local pc = FindFirstOf("PlayerController")
    if not lib or not lib:IsValid() then error("WidgetBlueprintLibrary not found") end
    if not pc or not pc:IsValid() then return nil end  -- no player yet; try again later
    local template = FindFirstOf(OVERLAY_HOST_CLASS)
    if not template or not template:IsValid() then return nil end  -- HUD not loaded yet; try later
    local widget = lib:Create(pc, template:GetClass(), pc)
    if not widget or not widget:IsValid() then
        -- Diagnostic: do object return values from UFunction calls work at all in this UE4SS build?
        local gs = StaticFindObject("/Script/Engine.Default__GameplayStatics")
        local okT, res = pcall(function() return gs:GetPlayerController(pc, 0) end)
        log("Overlay: Create returned nothing. Test call GetPlayerController -> " .. tostring(okT) .. ", "
            .. tostring(res and res.IsValid and res:IsValid() and res:GetFullName() or res))
        -- Fallback: build the (concrete) host widget directly.
        widget = StaticConstructObject(template:GetClass(), pc)
        if not widget or not widget:IsValid() then error("could not construct the host widget either") end
        log("Overlay: fallback - constructed host widget directly")
    end
    local tree = widget.WidgetTree
    if not tree or not tree:IsValid() then
        tree = StaticConstructObject(cTree, widget)
        widget.WidgetTree = tree
    end
    -- Our text becomes the root; the host's own elements are simply not shown.
    -- Fixed name (unique inside this widget's tree) so we can recognise it after a mod reload.
    local text = StaticConstructObject(cText, tree, FName(OVERLAY_TEXT_NAME))
    tree.RootWidget = text
    log("Overlay: widget created " .. widget:GetFullName())
    return widget, text
end

local function styleOverlay(text)
    text:SetText(FText(cfg.OverlayText))
    text:SetColorAndOpacity({ SpecifiedColor = { R = 0.1, G = 1.0, B = 0.1, A = 1.0 }, ColorUseRule = 0 })
    pcall(function() text.Font.Size = cfg.OverlayFontSize end)
end

---------------------------------------------------------------------------
-- Overlay method "hud" (default): draw the text every frame from the HUD's draw event.
-- AHUD::DrawHUD calls ReceiveDrawHUD each frame; while it runs, the HUD's DrawText works.
-- This avoids widgets entirely (in this UE4SS build, UObject return values from UFunction
-- calls come back invalid, which broke every widget attempt).
---------------------------------------------------------------------------
local hudDrawBroken = false
local hudDrawLogged = false
local OVERLAY_COLOR = { R = 0.1, G = 1.0, B = 0.1, A = 1.0 }

local function onDrawHud(self, sizeX, sizeY)
    if hudDrawBroken or cfg.OverlayMethod ~= "hud" or not cfg.ShowOverlay or not cfg.Enabled then return end
    local ok, err = pcall(function()
        local hud = self:get()
        hud:DrawText(cfg.OverlayText, OVERLAY_COLOR, cfg.OverlayX, cfg.OverlayY, nil, cfg.OverlayScale, false)
    end)
    if not ok then
        hudDrawBroken = true
        log("Overlay (hud): DrawText failed, overlay off: " .. tostring(err))
    elseif not hudDrawLogged then
        hudDrawLogged = true
        log("Overlay (hud): drawing '" .. cfg.OverlayText .. "' at " .. cfg.OverlayX .. "," .. cfg.OverlayY
            .. " on " .. self:get():GetFullName())
    end
end  -- registered at the end of the file (tryHook is defined later)

local function updateOverlay()  -- game thread only
    if cfg.OverlayMethod ~= "widget" then return end  -- widget method: experimental, didn't show in Sifu
    if overlayBroken then return end
    if os.clock() - lastOverlayCheck < 3 then return end
    lastOverlayCheck = os.clock()

    if not cfg.ShowOverlay then
        if overlay and overlay.widget:IsValid() then overlay.widget:RemoveFromParent() end
        return
    end

    local ok, err = pcall(function()
        local gi = FindFirstOf("GameInstance")
        if not gi or not gi:IsValid() then return end
        if not (overlay and overlay.widget:IsValid() and overlay.text:IsValid()) then
            overlay = nil
            -- After a mod reload our old widget is still in the game: reuse the first one, remove extras.
            -- (One search per mod load only, not per tick.)
            if not overlaySearched then
                overlaySearched = true
                local found = {}
                for _, cn in ipairs({ OVERLAY_HOST_CLASS, "UserWidget" }) do
                    for _, w in ipairs(FindAllOf(cn) or {}) do found[w:GetAddress()] = w end
                end
                for _, w in pairs(found) do
                    -- Ours = root widget is our named TextBlock, or the old raw-built name.
                    local wname = w:IsValid() and w:GetFName():ToString() or ""
                    local root = nil
                    if w:IsValid() and not wname:find("^Default__") then
                        pcall(function()
                            local tr = w.WidgetTree
                            if tr and tr:IsValid() then root = tr.RootWidget end
                        end)
                    end
                    local rootIsOurs = root and root:IsValid() and root:GetFName():ToString() == OVERLAY_TEXT_NAME
                    local oldStyle = wname:find("^" .. OVERLAY_NAME)  -- raw-built, never showed
                    if rootIsOurs or oldStyle then
                        local text = rootIsOurs and root or nil
                        if not overlay and not oldStyle and text then
                            overlay = { widget = w, text = text }
                            log("Overlay: reusing existing widget " .. w:GetFName():ToString())
                        else
                            w:RemoveFromParent()
                            log("Overlay: removed duplicate widget " .. w:GetFName():ToString())
                        end
                    end
                end
            end
            if not overlay then
                local w, t = createOverlay(gi)
                if not w then return end
                overlay = { widget = w, text = t }
                createdThisLoad = createdThisLoad + 1
                if createdThisLoad > 3 then error("created the overlay 3 times this load - stopping to avoid stacking widgets") end
            end
            styleOverlay(overlay.text)
        end
        -- Add once per level: the player controller is a new object after every level load.
        -- (IsInViewport isn't trustworthy here, so we don't rely on it.)
        local pc = FindFirstOf("PlayerController")
        local levelKey = pc and pc:IsValid() and pc:GetAddress() or nil
        if levelKey and overlay.levelKey ~= levelKey then
            overlay.levelKey = levelKey
            overlay.widget:RemoveFromParent()
            overlay.widget:AddToViewport(1000)
            overlay.widget:SetPositionInViewport({ X = cfg.OverlayX, Y = cfg.OverlayY }, false)
            log("Overlay: added to screen at " .. cfg.OverlayX .. "," .. cfg.OverlayY
                .. " (inViewport=" .. tostring(overlay.widget:IsInViewport()) .. ")")
        end
    end)
    if not ok then
        overlayBroken = true
        log("Overlay disabled after an error: " .. tostring(err))
    end
end

local lastError = nil
local function safe(where, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        local msg = where .. ": " .. tostring(err)
        if msg ~= lastError then  -- don't spam the same error
            log("ERROR " .. msg)
            notify("error - see UE4SS.log")
        end
        lastError = msg
    end
    return ok
end

---------------------------------------------------------------------------
-- State (reset every time a new arena objective appears)
---------------------------------------------------------------------------
local state
local objective = nil  -- the live ArenaWaveObjective, captured from the hook or a scan

local function resetState()
    state = {
        objAddr = nil,       -- address of the current ArenaWaveObjective
        origFinal = nil,     -- the arena's real final wave index
        sawWave = false,     -- a wave has run since the last (re)start
        lastCompleted = -1,  -- index of the last completed wave
        idleSince = nil,     -- os.clock() when waves stopped running
        lastRestart = -100,  -- os.clock() of our last wave restart
        loops = 0,           -- how many times we restarted the waves
        kills = 0,           -- enemies downed this arena
        finished = false,    -- fixed-count mode reached its target
    }
end
resetState()

---------------------------------------------------------------------------
-- Hooks (game events)
---------------------------------------------------------------------------
local function tryHook(path, fn)
    local ok, err = pcall(RegisterHook, path, fn)
    if ok then vlog("Hooked " .. path) else log("Could not hook " .. path .. " : " .. tostring(err)) end
end

local BIG_FINAL_WAVE = 999999
local adoptObjective  -- defined below

-- An arena enemy went down.
tryHook("/Script/Sifu.AIWaveRefillDirector:OnAIDownDetected", function(self, spawner)
    if clLogKill then safe("kill log", function() clLogKill(spawner:get()) end) end
    state.kills = state.kills + 1
    vlog("Enemy down. Kills this arena: " .. state.kills)
    if clOnKill then safe("keep bodies kill hook", clOnKill) end   -- Keep dead enemies: catch the body at once
    if state.kills % 25 == 0 then notify(state.kills .. " enemies down") end
end)

-- The objective is told a wave finished. This runs BEFORE the game's own code,
-- so raising the final wave index here stops the round from ending.
tryHook("/Script/Sifu.ArenaWaveObjective:OnWaveAndSituationComplete", function(self, waveIndex)
    local obj = self:get()
    local idx = waveIndex:get()
    safe("adopt", adoptObjective, obj)
    state.lastCompleted = idx
    vlog("Wave " .. tostring(idx) .. " complete (arena's final wave = " .. tostring(state.origFinal) .. ")")
end)

-- Diagnostics: does the director really start / finish waves?
tryHook("/Script/Sifu.AIWaveRefillDirector:BPE_OnWaveStarted", function(self, waveIndex)
    vlog("Director: wave " .. tostring(waveIndex:get()) .. " STARTED")
end)
tryHook("/Script/Sifu.AIWaveRefillDirector:BPE_OnWavesSequenceComplete", function(self)
    vlog("Director: whole wave sequence COMPLETE")
end)
tryHook("/Script/Sifu.AIWaveRefillDirector:BPE_OnRefillSequenceStarted", function(self, waveIndex)
    vlog("Director: refill sequence started (wave " .. tostring(waveIndex:get()) .. ")")
end)

---------------------------------------------------------------------------
-- Main loop
---------------------------------------------------------------------------
local function endArenaNormally(obj)
    state.finished = true
    if obj and obj:IsValid() and state.origFinal then
        obj.m_iFinalWaveIndex = state.origFinal
    end
    local gm = findLive("ArenaGameMode")
    if gm then
        log("Kill target reached (" .. state.kills .. ") - ending arena.")
        gm:BPF_TriggerEndArena()
    else
        log("Kill target reached, but ArenaGameMode not found.")
    end
end

-- The objective object persists between runs (it lives inside the challenge's class default),
-- so a value we changed earlier can still be there. Remember real values per objective,
-- and ask the challenge itself how many waves it has.
local realFinalByName = {}
local origBuckets = {}  -- ["<challenge>#<waveIdx>"] = { [archetype] = originalCount }

-- Persist the ORIGINAL values to a file, because a hot reload wipes Lua memory while the game
-- keeps our edited wave data. Without this, after a reload we'd mistake edited values for originals.
local persistPath = modDir .. "\\originals.lua"

local function savePersist()
    local f = io.open(persistPath, "w")
    if not f then log("Cannot write " .. persistPath); return end
    f:write("-- Written by InfiniteArena: the arenas' ORIGINAL values (used to restore). Safe to delete when the game is closed.\nreturn {\n  realFinal = {\n")
    for k, v in pairs(realFinalByName) do f:write(string.format("    [%q] = %d,\n", k, v)) end
    f:write("  },\n  buckets = {\n")
    for k, t in pairs(origBuckets) do
        f:write(string.format("    [%q] = {", k))
        for a, n in pairs(t) do f:write(string.format(" [%d] = %d,", a, n)) end
        f:write(" },\n")
    end
    f:write("  },\n}\n")
    f:close()
end

do
    local ok, data = pcall(dofile, persistPath)
    if ok and type(data) == "table" then
        realFinalByName = data.realFinal or {}
        origBuckets = data.buckets or {}
        log("Loaded saved original arena values from originals.lua")
    end
end

local function realFinalWave(obj)
    local name = obj:GetFullName()
    local current = obj.m_iFinalWaveIndex
    if current ~= BIG_FINAL_WAVE then
        if realFinalByName[name] ~= current then realFinalByName[name] = current; savePersist() end
        return current
    end
    if realFinalByName[name] then return realFinalByName[name] end
    -- Value was already changed (e.g. after a hot reload): ask the challenge (the objective's outer).
    local ok, n = pcall(function() return obj:GetOuter():BPF_GetNbWaves() end)
    if ok and type(n) == "number" and n > 0 then
        realFinalByName[name] = n - 1
        savePersist()
        log("Real final wave taken from the challenge's wave count: " .. (n - 1))
        return n - 1
    end
    log("WARNING: could not find the real final wave (" .. tostring(n) .. ").")
    return nil
end

---------------------------------------------------------------------------
-- Endless final wave: raise the enemy count of every enemy type in the last wave.
-- The wave data lives in the challenge description (the objective's outer).
---------------------------------------------------------------------------
local endlessChallenge = nil

local function bucketCount(buckets)
    local c = 0
    buckets:ForEach(function() c = c + 1 end)
    return c
end

-- Returns the enemy-type list of the wave to make endless.
-- Waves with an empty list are "placed" fights (enemies come from level spawners), so we
-- pick the LAST wave that actually has a list, up to the arena's final wave.
-- Pass fixedIdx to get a specific wave (used when restoring).
local function finalWaveBuckets(challenge, finalIdx, fixedIdx)
    local waves = challenge.m_RefillDescription.m_Waves
    local n = waves:GetArrayNum()
    if n == 0 then return nil, "challenge has no waves" end
    if fixedIdx then return waves[fixedIdx + 1].m_ArchetypesBuckets, nil, fixedIdx, n end
    local last = math.min(finalIdx or (n - 1), n - 1)
    for idx = last, 0, -1 do
        local b = waves[idx + 1].m_ArchetypesBuckets  -- Lua arrays start at 1
        if bucketCount(b) > 0 then return b, nil, idx, n end
    end
    return nil, "no wave in this arena has an enemy-type list (all placed fights)"
end

local function logWaves(challenge)
    local waves = challenge.m_RefillDescription.m_Waves
    for i = 1, waves:GetArrayNum() do
        local w = waves[i]
        local parts = {}
        w.m_ArchetypesBuckets:ForEach(function(k, v)
            local b = v:get()
            table.insert(parts, string.format("type%d x%d (max %d at once)", k:get(), b.m_iNumberInBucket, b.m_iMaxInCombat))
        end)
        vlog(string.format("  wave %d '%s': %s", i - 1, w.m_WaveName:ToString(), table.concat(parts, ", ")))
    end
end

-- Make the target wave of a challenge endless. finalIdx = the arena's real final wave (nil = last wave).
-- Returns the edited wave index, or nil.
local function makeChallengeEndless(challenge, finalIdx, quiet)
    local name = challenge:GetFullName()
    if not quiet then vlog("Challenge: " .. name); logWaves(challenge) end

    local buckets, err, idx, n = finalWaveBuckets(challenge, finalIdx)
    if not buckets then log("Endless wave: " .. tostring(err)); return nil end

    local saveKey = name .. "#" .. idx
    local saved = origBuckets[saveKey]
    local firstTime = saved == nil
    if firstTime then saved = {}; origBuckets[saveKey] = saved end
    buckets:ForEach(function(k, v)
        local key, b = k:get(), v:get()
        if firstTime then
            if b.m_iNumberInBucket == cfg.EndlessWaveSize then
                log("WARNING: wave already edited before this mod session - original count unknown (restart the game to reset).")
            else
                saved[key] = b.m_iNumberInBucket
            end
        end
        b.m_iNumberInBucket = cfg.EndlessWaveSize
    end)
    if firstTime then savePersist() end
    if not quiet then
        log(string.format("Wave %d of %d ('%s') made endless: %d enemies per type.", idx + 1, n,
            challenge.m_RefillDescription.m_Waves[idx + 1].m_WaveName:ToString(), cfg.EndlessWaveSize))
        logWaves(challenge)
    end
    return idx
end

-- Before a run: find the arena named in config (cfg.Arena = "<Folder>/<Challenge>") and edit it in advance,
-- so the very first run already has the endless wave. Called every few seconds while NOT in an arena.
local function arenaPath(a)
    local folder, chal = tostring(a):match("^(.-)/([^/]+)$")
    if not folder then return nil end
    return "/Game/Blueprints/Arena/Challenges/" .. folder .. "/" .. chal .. ".Default__" .. chal .. "_C"
end
local preAppliedLogged = {}
local preAppliedRound = nil  -- shown on the overlay
local lastPreApply = -100
local function preApplyConfiguredArena()
    if not cfg.Enabled or cfg.Mode ~= "longwave" or not cfg.Arena or cfg.Arena == "" then return end
    if os.clock() - lastPreApply < 5 then return end
    lastPreApply = os.clock()
    local path = arenaPath(cfg.Arena)
    if not path then log("Arena setting must look like \"H3_TheRain/TheRain_CHAL01_Wave\"."); return end
    local challenge = StaticFindObject(path)
    if not challenge or not challenge:IsValid() then return end  -- not loaded yet (menus still loading)
    -- The arena's real final wave: from the saved originals if we've seen it, else its last wave.
    local finalIdx = nil
    for objName, fin in pairs(realFinalByName) do
        if objName:find(challenge:GetFName():ToString(), 1, true) then finalIdx = fin end
    end
    local idx = makeChallengeEndless(challenge, finalIdx, preAppliedLogged[path])
    if idx and not preAppliedLogged[path] then
        preAppliedLogged[path] = true
        log("Pre-applied before the run: " .. cfg.Arena .. " round " .. (idx + 1) .. " is endless.")
    end
    preAppliedRound = idx and (idx + 1) or nil
end

-- Endless-arena fix 2026-12-05: normal arenas are only made endless when config.lua's Arena names them on purpose.
-- (Before, EVERY wave arena got the endless round + frozen timer, so normal arenas never ended.)
local function isTargetArena(obj)
    if not cfg.Arena or cfg.Arena == "" then return false end
    local chal = tostring(cfg.Arena):match("/([^/]+)$")
    return chal ~= nil and obj:GetFullName():find(chal .. ".Default__", 1, true) ~= nil
end

local function makeFinalWaveEndless(obj)
    if obj:GetFullName():find("Challenges/Custom/CustomLevel_", 1, true) then return end  -- Custom Level: managed by customlevel.lua
    if not isTargetArena(obj) then return end  -- normal arena not chosen in config.lua: leave it alone
    local challenge = obj:GetOuter()
    if not challenge or not challenge:IsValid() then log("Endless wave: challenge not found."); return end
    local idx = makeChallengeEndless(challenge, state.origFinal)
    if idx then
        state.endlessIdx = idx
        endlessChallenge = challenge
        notify(string.format("round %d set to endless", idx + 1))
    end
end

local function restoreFinalWave()
    local c = endlessChallenge
    endlessChallenge = nil
    if not c or not c:IsValid() then return end
    if state.endlessIdx == nil then return end
    local saved = origBuckets[c:GetFullName() .. "#" .. state.endlessIdx]
    if not saved then return end
    local buckets = finalWaveBuckets(c, state.origFinal, state.endlessIdx)
    if not buckets then return end
    buckets:ForEach(function(k, v)
        local orig = saved[k:get()]
        if orig then v:get().m_iNumberInBucket = orig end
    end)
    vlog("Restored the final wave's enemy counts.")
end

local function restoreObjective()
    if not cfg.RestoreOnExit then
        vlog("RestoreOnExit=false: keeping the edited wave data for the next run.")
        return
    end
    if objective and objective:IsValid() and state.origFinal then
        objective.m_iFinalWaveIndex = state.origFinal
        vlog("Restored final wave index to " .. state.origFinal)
    end
    safe("restore wave", restoreFinalWave)
end

-- Take control of an arena objective (new arena -> reset state).
adoptObjective = function(obj)
    if not cfg.Enabled or obj == nil or not obj:IsValid() then return end
    local addr = obj:GetAddress()
    if obj:GetFullName():find("Challenges/Custom/CustomLevel_", 1, true) then
        -- Custom Level: don't raise the final wave (a fixed enemy count must be able to end the arena normally).
        if state.objAddr ~= addr then state.objAddr = addr; objective = obj; log("Custom Level arena: using the customlevel.lua settings.") end
        return
    end
    if not isTargetArena(obj) then
        -- Normal arena: don't make it endless. Repair a final wave index we raised earlier this game session.
        if state.objAddr ~= addr then
            state.objAddr = addr
            objective = obj
            state.untouched = true
            if obj.m_iFinalWaveIndex == BIG_FINAL_WAVE then
                local real = realFinalWave(obj)
                if real then
                    obj.m_iFinalWaveIndex = real
                    log("Normal arena: final wave index restored to " .. real .. " (was raised earlier this session).")
                else
                    log("Normal arena: final wave index is raised, but the real value is unknown (restart Sifu to reset it).")
                end
            end
            vlog("Normal arena, left alone: " .. obj:GetFullName())
        end
        return
    end
    if state.objAddr ~= addr then
        local kills = state.kills  -- kills may already have been counted before we found the objective
        resetState()
        state.kills = kills
        objective = obj
        state.objAddr = addr
        state.origFinal = realFinalWave(obj)
        log("Arena detected: " .. obj:GetFullName())
        log("Original final wave index = " .. tostring(state.origFinal) .. " -> set to " .. BIG_FINAL_WAVE .. " so the round won't end by itself.")
        notify("ON - this round won't end")
        if cfg.Mode == "longwave" then
            safe("endless wave", makeFinalWaveEndless, obj)
        end
    end
    if not state.finished and obj.m_iFinalWaveIndex ~= BIG_FINAL_WAVE then
        obj.m_iFinalWaveIndex = BIG_FINAL_WAVE
    end
end

local lastDirAddr = nil

local function tick()
    if not cfg.Enabled then return end

    -- Arena still there?
    local director = findLive("AIWaveRefillDirector")
    if not director then
        if state.objAddr then
            log("Left the arena. Resetting.")
            safe("restore", restoreObjective)
        end
        if state.objAddr or state.kills > 0 then resetState() end
        objective = nil
        lastDirAddr = nil
        safe("pre-apply", preApplyConfiguredArena)  -- in menus: edit the configured arena before the run
        return
    end

    -- Restarted the arena / loaded another one? (the level's director is a new object)
    local dirAddr = director:GetAddress()
    if lastDirAddr ~= dirAddr then
        if lastDirAddr ~= nil then
            log("New arena run detected. Resetting.")
            safe("restore", restoreObjective)
            resetState()
            objective = nil
        end
        lastDirAddr = dirAddr
    end

    -- Find the objective by scan if the hook hasn't given it to us yet.
    if objective == nil or not objective:IsValid() then
        objective = findLive("ArenaWaveObjective")
        if objective then
            adoptObjective(objective)
        elseif not state.warnedNoObjective then
            state.warnedNoObjective = true
            vlog("Wave director found, objective not found yet (will grab it on the first wave completion).")
        end
    end
    local obj = objective
    if obj == nil then return end
    adoptObjective(obj)

    if state.finished or state.untouched then return end  -- untouched = normal arena: no timer freeze, no kill target

    -- Timer
    if cfg.FreezeTimer then
        obj:BPF_PauseChrono()
    end

    -- Fixed enemy count reached?
    if type(cfg.EnemyCount) == "number" and state.kills >= cfg.EnemyCount then
        endArenaNormally(obj)
        return
    end

    -- Waves: restart once the arena's real final wave has completed.
    -- (BPF_IsWaveInProgress always reports false in this game, so we rely on the completion hook.)
    local now = os.clock()
    local sequenceDone = cfg.Mode == "restart" and state.origFinal ~= nil and state.lastCompleted >= state.origFinal
    if sequenceDone and (now - state.lastRestart) > 3 then
        local idx = 0
        if cfg.LoopMode == "last" and state.origFinal then idx = state.origFinal end
        state.loops = state.loops + 1
        state.lastRestart = now
        state.lastCompleted = -1
        log(string.format("Final wave done - restarting wave %d (loop #%d).", idx, state.loops))
        local function try(label, fn)
            local ok, res = pcall(fn)
            log("  " .. label .. " -> " .. (ok and ("ok, returned " .. tostring(res)) or ("FAILED: " .. tostring(res))))
        end
        try("AI remaining before", function() return director:BPF_GetAIRemainingInCurrentWave() end)
        try("CancelCurrentWave",   function() return director:BPF_CancelCurrentWave() end)
        try("SetRefillEnabled",    function() return director:BPF_SetRefillEnabled(true) end)
        try("StartWave(" .. idx .. ")", function() return director:BPF_StartWave(idx) end)
        try("AI remaining after",  function() return director:BPF_GetAIRemainingInCurrentWave() end)
    end
end

LoopInGameThreadWithDelay(500, function()
    ExecuteInGameThread(function()
        updateOverlay()
        flushMessages()
        safe("tick", tick)
    end)
    return false  -- keep looping
end)

---------------------------------------------------------------------------
-- Live config: re-read config.lua whenever it changes (no reload, no restart needed).
-- (Code changes in Scripts\ are reloaded by UE4SS itself: EnableAutoReloadingLuaMods = 1.)
---------------------------------------------------------------------------
local configPath = modDir .. "\\config.lua"
local function readFile(p)
    local f = io.open(p, "r")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end
local lastConfigText = readFile(configPath)

-- Thread fix 2026-12-03: ALL Lua work runs on the game thread. LoopAsync runs on a separate thread, and Lua running on two
-- threads at once corrupts the Lua state (crash = abort in ucrtbase.dll; seen: "FindAllOf cannot be called with 0 parameters").
-- Fix 2 (same day): even the LoopAsync -> ExecuteInGameThread hand-off raced (crash in UE4SS + "Ref was not function"), so every
-- loop is now LoopInGameThreadWithDelay (game thread only). Never use LoopAsync / ExecuteWithDelay / ExecuteAsync in this mod.
LoopInGameThreadWithDelay(2000, function()
  ExecuteInGameThread(function()
    local text = readFile(configPath)
    if text and text ~= lastConfigText then
        lastConfigText = text
        do
            safe("config reload", function()
                cfg = loadConfig()
                log(string.format("Config reloaded. Enabled=%s Mode=%s EndlessWaveSize=%s EnemyCount=%s",
                    tostring(cfg.Enabled), tostring(cfg.Mode), tostring(cfg.EndlessWaveSize), tostring(cfg.EnemyCount)))
                notify("config reloaded")
                -- Overlay follows the config live (text, position, on/off); a save also retries after an error.
                overlayBroken = false
                lastOverlayCheck = -100
                if overlay and overlay.widget:IsValid() and overlay.text:IsValid() then
                    styleOverlay(overlay.text)
                    if cfg.ShowOverlay and overlay.widget:IsInViewport() then
                        overlay.widget:SetPositionInViewport({ X = cfg.OverlayX, Y = cfg.OverlayY }, false)
                    end
                end
                -- Re-apply wave edits with the new values (they apply when the next run starts).
                if cfg.Enabled and cfg.Mode == "longwave" and objective and objective:IsValid() then
                    makeFinalWaveEndless(objective)
                end
            end)
        end
    end
  end)
    return false
end)

---------------------------------------------------------------------------
-- Hotkeys
---------------------------------------------------------------------------
local function dumpActors()
    local path = modDir .. "\\actors_dump.txt"
    local f, err = io.open(path, "w")
    if not f then log("Cannot write " .. path .. ": " .. tostring(err)); return end

    local actors = FindAllOf("Actor") or {}
    local counts, order = {}, {}
    local interesting = {}
    for _, a in ipairs(actors) do
        if a:IsValid() then
            local cls = a:GetClass():GetFName():ToString()
            if not counts[cls] then counts[cls] = 0; table.insert(order, cls) end
            counts[cls] = counts[cls] + 1
            if cls:find("Arena") or cls:find("Wave") or cls:find("Spawner") or cls:find("AICharacter")
                or cls:find("GameMode") or cls:find("GameState") or cls:find("Situation") then
                table.insert(interesting, a:GetFullName())
            end
        end
    end
    table.sort(order, function(x, y) return counts[x] > counts[y] end)

    f:write("== Actors by class (" .. #actors .. " total) ==\n")
    for _, cls in ipairs(order) do f:write(string.format("%6d  %s\n", counts[cls], cls)) end
    f:write("\n== Arena-related actors ==\n")
    for _, n in ipairs(interesting) do f:write(n .. "\n") end

    f:write("\n== Arena objects (non-actors) ==\n")
    for _, cn in ipairs({ "BaseArenaObjective", "ArenaChallengeDescription", "AIWaveRefillDirector" }) do
        for _, o in ipairs(FindAllOf(cn) or {}) do
            if o:IsValid() then f:write(cn .. ": " .. o:GetFullName() .. "\n") end
        end
    end
    -- Texts that are on screen right now (to find a HUD element we can show messages in).
    -- (A scan of all HUD texts used to be here: reading raw TextBlock properties crashed the game. Don't re-add it.)
    f:close()
    log("Wrote " .. #actors .. " actors to " .. path)
end

local function status()
    log(string.format("Status: inArena=%s origFinal=%s lastCompleted=%s loops=%d kills=%d finished=%s",
        tostring(state.objAddr ~= nil), tostring(state.origFinal), tostring(state.lastCompleted),
        state.loops, state.kills, tostring(state.finished)))
    local d = findLive("AIWaveRefillDirector")
    if d then log("Director: " .. d:GetFullName() .. " waveInProgress=" .. tostring(d:BPF_IsWaveInProgress())) end
end

local function bindKey(name, fn)
    local k = Key[name]
    if not k then log("Unknown key name '" .. tostring(name) .. "' in config.lua"); return end
    local lastPress = -10
    RegisterKeyBind(k, function()
        -- Ignore repeated presses within 2 s (a double F7 press ran the heavy dump twice).
        if os.clock() - lastPress < 2 then return end
        lastPress = os.clock()
        ExecuteInGameThread(function() safe(name .. " hotkey", fn) end)
    end)
    vlog("Hotkey " .. name .. " bound.")
end

bindKey(cfg.DumpKey, dumpActors)
bindKey(cfg.StatusKey, function()
    status()
    notify(string.format("active - %d kills, mode %s", state.kills, tostring(cfg.Mode)))
end)

notify("loaded (mode: " .. tostring(cfg.Mode) .. ")")

tryHook("/Script/Engine.HUD:ReceiveDrawHUD", onDrawHud)

---------------------------------------------------------------------------
-- Heartbeat for the external debug overlay (Desktop\SifuMod\tools\overlay.bat).
-- Every second, write the mod's status to status.txt. The overlay shows it over the game
-- and turns grey when the file stops updating (mod stopped / game closed or crashed).
---------------------------------------------------------------------------
local statusPath = modDir .. "\\status.txt"
LoopInGameThreadWithDelay(1000, function()
  ExecuteInGameThread(function()   -- thread fix 2026-12-03 (see the config watcher)
    local f = io.open(statusPath, "w")
    if f then
        -- In an arena as soon as the level's wave director exists (the objective only shows up after round 1).
        local inArena = lastDirAddr ~= nil or state.objAddr ~= nil
        f:write("time=", os.time(), "\n")
        f:write("enabled=", tostring(cfg.Enabled), "\n")
        f:write("mode=", tostring(cfg.Mode), "\n")
        f:write("inArena=", tostring(inArena), "\n")
        f:write("kills=", tostring(state.kills), "\n")
        f:write("endlessRound=", state.endlessIdx and tostring(state.endlessIdx + 1) or "-", "\n")
        f:write("lastWaveDone=", tostring(state.lastCompleted + 1), "\n")
        f:write("arena=", tostring(cfg.Arena), "\n")
        f:write("preApplied=", preAppliedRound and ("round " .. preAppliedRound) or "no", "\n")
        if clRun and clRun.dir then                    -- scoring (Phase 3d): the Custom Level run's numbers
            f:write("runTime=", string.format("%d", math.floor(clRun.time)), "\n")
            f:write("runKills=", tostring(clRun.kills), "\n")
            f:write("runStyle=", tostring(clRun.style), "\n")
            f:write("runLive=", tostring(clRun.active and lastDirAddr ~= nil), "\n")
        end
        f:close()
    end
  end)
    return false
end)

---------------------------------------------------------------------------
-- CUSTOM LEVEL settings (customlevel.lua, written by the settings window).
-- The Custom Level challenge (pak mod) has one wave with all 6 enemy types, each with a weapon pool.
-- Before a run (= while no arena is loaded), write the settings into its class default object.
-- The game reads wave data when the run starts, so changes apply to the NEXT run.
---------------------------------------------------------------------------
-- one challenge per map (2026-12-25); every map gets the same settings. The first one must exist, the others only in newer paks.
local CL_CHALLENGES = { "CustomLevel_Wave", "CustomLevel_Rain" }      -- club, the Rain
local function clChallenge(name)
    local o = StaticFindObject("/Game/Blueprints/Arena/Challenges/Custom/" .. name .. ".Default__" .. name .. "_C")
    return (o and o:IsValid()) and o or nil
end
local CL_FILE   = modDir .. "/customlevel.lua"
local CL_STATUS = modDir .. "/customlevel_status.txt"
local CL_REQUEST = modDir .. "/open_window.request"   -- Linux: "show the settings window" (the window deletes it when seen)
local clReqTime = nil                                  -- os.time() of the last request not yet checked
-- used while customlevel.lua doesn't exist; the same values as the settings windows' "Defaults" button
local CL_DEFAULT_TEXT = [[
return {
    Infinite = true, Count = 50, MaxAtOnce = 8, Weapons = true, KeepBodies = false,
    Mix = { Servant = 40, Grunt = 25, Flashkick = 15, BigGuy = 10, Bodyguard = 10, Firedisciple = 0 },
    WeaponMix = { Bottle = 15, WoodenStick = 15, WoodBat = 15, BoStaff = 15, MetalBat = 15, Knife = 15, Machete = 10 },
}
]]
-- the settings window (opened by F6 / menu event) ships inside the mod folder: Mods/InfiniteArena/tools/customlevel.ps1
-- (2026-12-05: was <user folder>/Desktop/SifuMod/tools, which broke for other install spots and OneDrive desktops)
local CL_WINDOW = modDir:gsub("\\", "/") .. "/tools/customlevel.ps1"
local CL_TYPES  = { [1] = "Servant", [2] = "Grunt", [3] = "Flashkick", [4] = "BigGuy", [5] = "Bodyguard", [6] = "Firedisciple" }
local CL_ORDER  = { "Servant", "Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple" }
-- stronger variants: plan keys "<Type>_Adv" / "<Type>_Mini" (= row CL_<key> in the pak's tier table); key -> its type
local CL_TIERS, CL_TIER_TYPE = {}, {}
for _, t in ipairs(CL_ORDER) do
    if t ~= "Servant" then
        for _, tier in ipairs({ "Adv", "Mini" }) do
            table.insert(CL_TIERS, t .. "_" .. tier); CL_TIER_TYPE[t .. "_" .. tier] = t
        end
    end
end
local CL_KEYS = {}      -- everything a plan can hold: the 6 types + their tiers
for _, t in ipairs(CL_ORDER) do table.insert(CL_KEYS, t) end
for _, t in ipairs(CL_TIERS) do table.insert(CL_KEYS, t) end
-- bosses (Phase 5, 2026-12-25): "<Boss>_Full" (2 phases) / "<Boss>_Single" (1 phase) = row CL_<key> in the same table. Fengjie = Jinfeng.
local CL_BOSSES = { "Fajar", "Sean", "Kuroki", "Fengjie", "Yang" }
local CL_SLOT_KEYS = {} -- everything that borrows a boss slot (7-11), bosses first
for _, b in ipairs(CL_BOSSES) do
    table.insert(CL_SLOT_KEYS, b .. "_Full"); table.insert(CL_SLOT_KEYS, b .. "_Single")
end
for _, t in ipairs(CL_TIERS) do table.insert(CL_SLOT_KEYS, t) end
local CL_ALL_KEYS = {}  -- the 6 types + everything in a boss slot
for _, t in ipairs(CL_ORDER) do table.insert(CL_ALL_KEYS, t) end
for _, t in ipairs(CL_SLOT_KEYS) do table.insert(CL_ALL_KEYS, t) end
local CL_WEAPON_NUMBER = 50     -- total weapons in the pool (split by WeaponMix); the pak's default per weapon
-- which type may carry which weapon. From the game's own data (2026-12-17): every enemy-type/weapon pair used in the
-- 121 arena challenges' waves. Flashkick, BigGuy and Bodyguard never carry one; Firedisciples only the bo staff;
-- Servants never the knife or bo staff; Grunts never the bo staff.
local CL_ARMED = {
    Servant      = { Bottle = true, WoodenStick = true, WoodBat = true, MetalBat = true, Machete = true },
    Grunt        = { Bottle = true, WoodenStick = true, WoodBat = true, MetalBat = true, Knife = true, Machete = true },
    Firedisciple = { BoStaff = true },
}
-- weapon class name in the pak -> name in customlevel.lua
local CL_WEAPONS = { BP_Throwable_Bottle_C = "Bottle", BP_Weapon_WoodenStick_C = "WoodenStick", BP_Weapon_WoodBat_C = "WoodBat",
                     BP_Weapon_BoStaff_C = "BoStaff", BP_Weapon_MetalBat_C = "MetalBat",
                     BPWeapon_Kodachi_C = "Knife", BP_Weapon_Machete_C = "Machete" }
local CL_WEAPON_ORDER = { "Bottle", "WoodenStick", "WoodBat", "BoStaff", "MetalBat", "Knife", "Machete" }

-- weapon name -> number in the pool (0 = never). Missing WeaponMix = all equal.
local function clWeaponNumbers(s)
    local mix, total = {}, 0
    for _, w in ipairs(CL_WEAPON_ORDER) do
        local v = (type(s.WeaponMix) == "table") and (tonumber(s.WeaponMix[w]) or 0) or 1
        if v < 0 then v = 0 end
        mix[w] = v; total = total + v
    end
    local nums = {}
    for _, w in ipairs(CL_WEAPON_ORDER) do
        nums[w] = (total > 0 and mix[w] > 0) and math.max(1, math.floor(mix[w] / total * CL_WEAPON_NUMBER + 0.5)) or 0
    end
    return nums, total > 0
end
local clLastText, clLastAddr, clPending = nil, nil, true

-- The map (customlevel.lua: Map = "club" / "rain", 2026-12-25). The Arenas menu has ONE Custom Level slot; the mod points that slot at the
-- chosen map's challenge. The list exists twice (the class default + the game's live copy): both are written. Only while no arena is
-- loaded or loading: at the start of the session, or while a challenge is focused in the Arenas menu.
local clMap = {
    all = { club = { "CustomLevel_Wave", "the club" }, rain = { "CustomLevel_Rain", "The Rain" } },
    want = nil, done = nil,         -- chosen in the settings / what the menu slot points at now
    inMenu = false, ranArena = false, missing = false,
}
function clMap.point(class)
    local objs, live = { StaticFindObject("/Game/Blueprints/Arena/BP_ArenaSettings.Default__BP_ArenaSettings_C") }, 0
    for _, s in ipairs(FindAllOf("BP_ArenaSettings_C") or {}) do table.insert(objs, s) end
    for _, s in ipairs(objs) do
        if s and s:IsValid() then
            local cards = s.m_ArenaBatches
            for i = 1, cards:GetArrayNum() do
                if cards[i].m_IdentifierTag.TagName:ToString() == "Arena.Batch.16" then
                    local list = cards[i].m_ChallengesList
                    -- never touch a slot that isn't ours (pak missing or changed)
                    if list:GetArrayNum() >= 1 and list[1]:GetFullName():find("Challenges/Custom/CustomLevel_", 1, true) then
                        list[1] = class
                        if not s:GetFullName():find("Default__", 1, true) then live = live + 1 end
                    end
                end
            end
        end
    end
    return live > 0
end
function clMap.update()
    if lastDirAddr then clMap.ranArena = true; clMap.inMenu = false; return end
    if not clMap.want or clMap.want == clMap.done then return end
    if clMap.ranArena and not clMap.inMenu then return end      -- maybe loading a run right now
    local name = clMap.all[clMap.want][1]
    local class = StaticFindObject("/Game/Blueprints/Arena/Challenges/Custom/" .. name .. "." .. name .. "_C")
    clMap.missing = not (class and class:IsValid())
    if clMap.missing then return end
    if clMap.point(class) then
        clMap.done = clMap.want
        clPending = true                                        -- refresh the status line
        log("Custom Level map: " .. clMap.all[clMap.want][2])
    end
end
function clMap.text()
    local t = "Map: " .. clMap.all[clMap.want][2]
    if clMap.want == clMap.done then return t end
    if clMap.missing then return t .. " WARNING: this map needs the new pak (restart Sifu)" end
    return t .. " (once you're back in the Arenas menu)"
end
local clMatched, clUnknown = 0, nil     -- weapon-class check of the last apply
local clArmedCount = 0                  -- weapon slots actually switched on in the last apply
-- Global per-pool AI cap (GlobalAISettings.m_iArenaMaxAICharactersPerPool, 10 in the game). An arena pre-creates one pool of
-- characters per enemy variant row of its archetype bank, so at most rows x cap enemies of a type can exist at once.
-- Custom Level raises it as far as its settings need; any other challenge gets the original value back.
-- the smallest number over the maps' banks (club 4/3/2/2/1/1, the Rain 2/2/1/2/1/1)
local CL_BANK_ROWS = { Servant = 2, Grunt = 2, Flashkick = 1, BigGuy = 2, Bodyguard = 1, Firedisciple = 1 }
local CL_POOL_LIMIT = 60          -- never above this (memory: every pool is filled when the arena loads)
local CL_KEEP_BODIES_POOL = 40    -- per-pool cap while "keep dead enemies" is on
local clKeepBodies = false        -- from customlevel.lua KeepBodies
local clPoolOrig = nil
local function clGlobalAI()
    local g = StaticFindObject("/Script/Sifu.Default__GlobalAISettings")
    if g and g:IsValid() then
        if not clPoolOrig then clPoolOrig = g.m_iArenaMaxAICharactersPerPool; log("[PoolCap] original per-pool cap = " .. tostring(clPoolOrig)) end
        return g
    end
end
-- research (test 13): dead enemies are replaced by "impostor" bodies; these engine settings limit corpses / impostors
pcall(function()
    local s = StaticFindObject("/Script/SCCore.Default__SCCoreSettings")
    if not (s and s:IsValid()) then log("[Corpses] SCCoreSettings not found"); return end
    local parts = {}
    for _, name in ipairs({ "m_fMaxAICharacterCorpseTimeout", "m_iMaxAICharacterCorpse", "m_iMaxAIImpostors",
                            "m_fDelayBeforeImpostorCopyPose", "m_fDelayBeforeShowImpostor", "m_bActorPoolsEnabled" }) do
        local ok, v = pcall(function() return s[name] end)
        table.insert(parts, name .. "=" .. (ok and tostring(v) or "err"))
    end
    log("[Corpses] " .. table.concat(parts, " "))
end)
-- research (2026-11-27): how many enemies may engage (move/circle) without attacking, per domination step (int32[4])
pcall(function()
    local g = StaticFindObject("/Script/Sifu.Default__GlobalAISettings")
    if not (g and g:IsValid()) then log("[Engage] GlobalAISettings not found"); return end
    for _, name in ipairs({ "m_MaxIndirectOponentPerDominationGauge", "m_DominationGaugeSteps" }) do
        local ok, v = pcall(function() return g[name] end)
        local parts = { "type=" .. type(v), "tostring=" .. tostring(v) }
        if ok and type(v) == "userdata" then
            for i = 0, 4 do
                local ok2, x = pcall(function() return v[i] end)
                table.insert(parts, "[" .. i .. "]=" .. (ok2 and tostring(x) or "err"))
            end
        end
        log("[Engage] " .. name .. ": ok=" .. tostring(ok) .. " " .. table.concat(parts, " "))
    end
    for _, o in ipairs(FindAllOf("GlobalAISettings") or {}) do
        log("[Engage] instance: " .. o:GetFullName() .. " class " .. o:GetClass():GetFullName() .. " poolcap " .. tostring(o.m_iArenaMaxAICharactersPerPool)
            .. " indirect[0] " .. tostring(o.m_MaxIndirectOponentPerDominationGauge))
    end
end)

local function clSetPoolCap(n, why)
    local g = clGlobalAI()
    if not g then return nil end
    if g.m_iArenaMaxAICharactersPerPool ~= n then
        g.m_iArenaMaxAICharactersPerPool = n
        log("[PoolCap] per-pool cap -> " .. n .. " (" .. why .. ")")
    end
    return n
end

local function clWriteStatus(line)
    local f = io.open(CL_STATUS, "w")
    if f then f:write(os.date("%H:%M:%S"), " ", line, "\n"); f:close() end
end

-- Turn the settings into per-type (count, max at once).
-- MixMode "percent" (default): Mix = shares. MixMode "exact" (2026-12-17): Exact = a number per type;
-- with Infinite it's how many of that type fight at once (MaxAtOnce = their sum), with a fixed count it's how many of that
-- type come in total (Count = their sum; at once per type = share of MaxAtOnce as in percent mode).
-- Stronger variants (2026-12-19): percent mode: AdvPct / MiniPct = % of that type, the rest are regular. Exact mode: three independent
-- numbers per type: Exact = regular ones, AdvNum, MiniNum (the user's choice: nothing to add up or contradict). The result has one entry per type (= its regulars) and per tier ("Grunt_Adv", "Grunt_Mini").
local function clPlan(s)
    local exact = (s.MixMode == "exact") and type(s.Exact) == "table"
    local src = exact and s.Exact or s.Mix
    local mix, total = {}, 0
    for _, t in ipairs(CL_ORDER) do
        local v = math.floor(tonumber(src and src[t]) or 0)
        if v < 0 then v = 0 end
        mix[t] = v; total = total + v
    end
    local function tierVal(name, t)
        local tab = s[name]
        return math.max(0, math.floor(tonumber(type(tab) == "table" and tab[t] or 0) or 0))
    end
    local clipped = nil
    for _, t in ipairs(CL_ORDER) do
        if t ~= "Servant" then
            local mini = tierVal(exact and "MiniNum" or "MiniPct", t)
            local adv = tierVal(exact and "AdvNum" or "AdvPct", t)
            if exact then
                mix[t .. "_Adv"] = adv; mix[t .. "_Mini"] = mini
                total = total + adv + mini
            else
                if mix[t] > 0 and mini + adv > 100 then clipped = t end
                mini = math.min(mini, 100); adv = math.min(adv, 100 - mini)
                mix[t .. "_Adv"] = adv * mix[t]; mix[t .. "_Mini"] = mini * mix[t]
                mix[t] = (100 - adv - mini) * mix[t]
            end
        elseif not exact then mix[t] = mix[t] * 100 end
    end
    if not exact then total = total * 100 end
    local empty = total == 0
    if empty then mix.Servant = 1; total = 1 end
    local maxAt = math.max(1, math.floor(tonumber(s.MaxAtOnce) or 8))
    local infinite = s.Infinite ~= false
    local count = math.max(1, math.floor(tonumber(s.Count) or 50))
    if exact then
        if infinite then maxAt = total else count = total end
    end
    local plan = {}
    -- max at once per type: share of maxAt, at least 1 for any active type
    for _, t in ipairs(CL_KEYS) do
        local p = mix[t] / total
        plan[t] = { pct = p, max = (p > 0) and math.max(1, math.floor(p * maxAt + 0.5)) or 0, count = 0 }
        if exact and infinite then plan[t].max = mix[t] end
    end
    plan.clipped, plan.empty = clipped, empty
    if infinite then
        for _, t in ipairs(CL_KEYS) do plan[t].count = (plan[t].pct > 0) and -1 or 0 end
    elseif exact then
        for _, t in ipairs(CL_KEYS) do
            plan[t].count = mix[t]
            if mix[t] == 0 then plan[t].max = 0 end
        end
    else
        -- exact total: largest-remainder split
        local used, rest = 0, {}
        for _, t in ipairs(CL_KEYS) do
            local exact = plan[t].pct * count
            plan[t].count = math.floor(exact); used = used + plan[t].count
            table.insert(rest, { t = t, r = exact - math.floor(exact) })
        end
        table.sort(rest, function(a, b) return a.r > b.r end)
        local i = 1
        while used < count and #rest > 0 do
            plan[rest[i].t].count = plan[rest[i].t].count + 1; used = used + 1
            i = i % #rest + 1
        end
        for _, t in ipairs(CL_KEYS) do if plan[t].count == 0 then plan[t].max = 0 end end
    end
    return plan, maxAt, infinite, count, exact
end

-- Boss mode (2026-12-25): BossMode = true, Bosses = { <Boss> = number }, BossStyle = "full" / "single", BossJoin = true lets the regular
-- enemies (all their own settings) join in. The bosses all fight at once, on top of the regular enemies' "at once". Infinite counts for
-- both: beaten bosses are replaced; with a fixed count the bosses' numbers are their totals.
local function clAddBosses(s, plan, maxAt, infinite)
    for _, key in ipairs(CL_SLOT_KEYS) do plan[key] = plan[key] or { pct = 0, max = 0, count = 0 } end
    if s.BossMode ~= true or type(s.Bosses) ~= "table" then return maxAt, 0 end
    local style, sum = (s.BossStyle == "single") and "_Single" or "_Full", 0
    for _, b in ipairs(CL_BOSSES) do
        local n = math.max(0, math.floor(tonumber(s.Bosses[b]) or 0))
        if n > 0 then plan[b .. style] = { pct = 0, max = n, count = infinite and -1 or n }; sum = sum + n end
    end
    if sum == 0 then return maxAt, 0 end            -- no boss chosen: a normal run
    if s.BossJoin ~= true or plan.empty then
        for _, t in ipairs(CL_KEYS) do plan[t].max, plan[t].count = 0, 0 end
        maxAt = 0
    end
    return maxAt + sum, sum
end

-- Stronger variants (2026-12-19): "Adv" and "Mini" (mini-boss) tiers of every type except the Servant (the game has none for it).
-- A wave counts enemies per slot (EAIArchetype) only, so each tier in use borrows one of the 5 boss slots 7-11 (= at most 5 tiers at
-- once). The pak's table Bank_CustomLevel_Tiers has one row per tier (CL_<Type>_<Tier>); its m_eAIArchetype says which slot it fills.
-- The game loads a fresh enemy bank at every (re)start, copied from its parent tables; that table is one of them and the pak keeps it
-- loaded through the challenge (m_CLTierTable), also in the menus. So the slots must be written there BEFORE a run starts.
local CL_TIER_TABLE = "/Game/DB/Arena/ArchetypeBanks/TheDancefloor_Banks/Bank_CustomLevel_Tiers.Bank_CustomLevel_Tiers"
local clSlotKey = {}         -- slot (7-11) -> plan key of the tier that uses it
local clBigGuySlots = 0      -- mask bits of the slots used by BigGuy tiers
-- writes the slots into the tier table; returns false if the table or a row in use is missing (old pak)
local function clWriteTierSlots()
    local t = StaticFindObject(CL_TIER_TABLE)
    if not (t and t:IsValid()) then return false end
    local want = {}
    for slot, key in pairs(clSlotKey) do want[key] = slot end
    local complete = true
    for _, key in ipairs(CL_SLOT_KEYS) do
        local slot = want[key] or 0
        local ok, r = pcall(function() return t:FindRow("CL_" .. key) end)
        if ok and r then
            if r.m_eAIArchetype ~= slot then r.m_eAIArchetype = slot end
        elseif slot ~= 0 then complete = false end      -- a row the installed pak doesn't have (bosses need the 2026-12-25 pak)
    end
    return complete
end

local function clApply(s)
    if not clChallenge(CL_CHALLENGES[1]) then return false, "Custom Level not loaded yet (pak mod missing?)" end
    clMap.want = (type(s.Map) == "string" and clMap.all[s.Map]) and s.Map or "club"
    clMap.update()
    local plan, maxAt, infinite, count, exact = clPlan(s)
    local bossCount
    maxAt, bossCount = clAddBosses(s, plan, maxAt, infinite)
    if bossCount > 0 then count = bossCount + ((s.BossJoin == true and not plan.empty) and count or 0) end     -- for the status line
    local wnums, anyWeapon = clWeaponNumbers(s)
    local weapons = (s.Weapons ~= false) and anyWeapon
    local parts = {}
    clMatched, clUnknown = 0, nil
    clArmedCount = 0
    -- give every tier in use a boss slot (7-11), and tell the pak's tier table
    clSlotKey, clBigGuySlots = {}, 0
    local slotNext, tierDropped = 7, {}
    for _, key in ipairs(CL_SLOT_KEYS) do
        if plan[key].max > 0 then
            if slotNext <= 11 then
                clSlotKey[slotNext] = key
                if CL_TIER_TYPE[key] == "BigGuy" then clBigGuySlots = clBigGuySlots | (1 << slotNext) end
                slotNext = slotNext + 1
            else table.insert(tierDropped, key); plan[key].max = 0; plan[key].count = 0 end
        end
    end
    local tiersOk = clWriteTierSlots()
    local function writeBuckets(wave, first)        -- first = the map whose numbers go into the status line
      wave.m_ArchetypesBuckets:ForEach(function(k, v)
        local slot = k:get()
        local key = CL_TYPES[slot] or clSlotKey[slot]       -- what this slot spawns
        local name = key and (CL_TIER_TYPE[key] or key)     -- its enemy type (weapon rules)
        local b = v:get()
        local pl = key and plan[key]
        if not pl and slot >= 7 then pl = { count = 0, max = 0 } end    -- boss slot not in use: off
        if pl then
            b.m_iNumberInBucket = pl.count
            b.m_iMaxInCombat = pl.max
            local wb = b.m_WeaponBuckets
            for i = 1, wb:GetArrayNum() do
                local n = 0
                if weapons and CL_ARMED[name] then
                    local wc = wb[i].m_WeaponClass
                    local wname = (wc and wc:IsValid()) and CL_WEAPONS[wc:GetFName():ToString()] or nil
                    n = (wname and CL_ARMED[name][wname]) and wnums[wname] or 0
                    if n > 0 then clArmedCount = clArmedCount + 1 end
                    if wname then clMatched = clMatched + 1
                    else clUnknown = (wc and wc:IsValid()) and wc:GetFName():ToString() or "invalid class" end
                end
                wb[i].m_iWeaponNumber = n
            end
            if first and pl.count ~= 0 then
                table.insert(parts, string.format("%s %s (max %d)", (key:gsub("_", " ")), pl.count == -1 and "inf" or tostring(pl.count), pl.max))
            end
        end
      end)
    end
    -- per-pool cap needed so every type can reach its own "max at once"
    local need = clPoolOrig or 10
    for _, t in ipairs(CL_ALL_KEYS) do
        local pl = plan[t]
        if pl.max > 0 then need = math.max(need, math.ceil(pl.max / (CL_BANK_ROWS[t] or 1))) end
    end
    clKeepBodies = (s.KeepBodies == true)
    -- kept bodies never return to the pool. Not with bosses: the cap counts for every row of the bank, and bosses are heavy
    -- (the bodies that stay are the impostor copies anyway, section 14 of CLAUDE.md).
    if clKeepBodies and bossCount == 0 then need = math.max(need, CL_KEEP_BODIES_POOL) end
    need = math.min(need, CL_POOL_LIMIT)
    local cap = clSetPoolCap(need, "Custom Level settings")
    -- the game only sends new enemies once fewer than the minimum are left, so minimum = maximum keeps the fight full
    -- (2026-12-24: it was maxAt - 2, so 5 at once dropped to 3). Never more than the types' own maximums add up to.
    local sumMax = 0
    for _, t in ipairs(CL_ALL_KEYS) do sumMax = sumMax + plan[t].max end
    local lo = math.max(1, math.min(maxAt, sumMax))
    for i, name in ipairs(CL_CHALLENGES) do
        local cdo = clChallenge(name)
        if cdo then
            local wave = cdo.m_RefillDescription.m_Waves[1]
            writeBuckets(wave, i == 1)
            wave.m_iMinMaxInCombat.LowerBound.Value = lo
            wave.m_iMinMaxInCombat.UpperBound.Value = maxAt
            -- the wave objective must end after wave 0 (a fixed count then ends the arena normally)
            pcall(function()
                local obj = StaticFindObject("/Game/Blueprints/Arena/Challenges/Custom/" .. name .. ".Default__" .. name .. "_C:BP_ArenaWaveObjective_C_0")
                if obj and obj:IsValid() then
                    obj.m_iFinalWaveIndex = 0
                    obj.m_bUseChrono = true         -- the game's own HUD timer (Phase 3d)
                end
            end)
        end
    end
    local wparts = {}
    if weapons then
        for _, w in ipairs(CL_WEAPON_ORDER) do if wnums[w] > 0 then table.insert(wparts, w .. " " .. wnums[w]) end end
    end
    local summary = string.format("%s, %d at once (%d-%d): %s. Weapons (only on enemies that use them in the game): %s",
        (infinite and "INFINITE" or (count .. " enemies")) .. (exact and " (exact numbers)" or "") .. (bossCount > 0 and " BOSS MODE" or ""), maxAt, lo, maxAt, table.concat(parts, ", "),
        weapons and table.concat(wparts, ", ") or "OFF")
    summary = summary .. ". Pool cap " .. tostring(cap or "?") .. (clKeepBodies and ". Dead enemies STAY" or "")
    if next(clSlotKey) and not tiersOk then summary = summary .. "  WARNING: Adv / mini-bosses / bosses need the new pak (restart Sifu)" end
    if #tierDropped > 0 then summary = summary .. "  WARNING: only 5 stronger kinds at once, left out: " .. table.concat(tierDropped, ", ") end
    if plan.clipped then summary = summary .. "  WARNING: " .. plan.clipped .. ": Adv % + mini-boss % is more than 100" end
    if clUnknown then summary = summary .. "  WARNING: unknown weapon class " .. clUnknown end
    if weapons and clMatched == 0 then summary = summary .. "  WARNING: no weapon recognised" end
    if weapons and clMatched > 0 and clArmedCount == 0 then
        summary = summary .. "  NOTE: no chosen enemy type can use the chosen weapons (bo staff = Firedisciples only, knife = Grunts only)"
    end
    return true, clMap.text() .. ". " .. summary
end

LoopInGameThreadWithDelay(2000, function()
    ExecuteInGameThread(function()
        safe("customlevel", function()
            -- Linux: a request still there after about 3 s = the settings window isn't running (shown on the UE4SS console + log)
            if clReqTime and os.time() - clReqTime >= 3 then
                clReqTime = nil
                local rf = io.open(CL_REQUEST, "r")
                if rf then
                    rf:close()
                    log("Settings window NOT RUNNING: start it from the app menu ('Sifu Custom Level settings') or add it to"
                        .. " Sifu's Steam launch options (see INSTALLATION_GUIDE.md, Linux).")
                end
            end
            -- No customlevel.lua yet (e.g. Linux, where the Windows window can't run): use the built-in defaults, so the
            -- Custom Level still gets its settings + the game's timer (2026-12-05: a Linux tester had no timer because of this).
            local text = readFile(CL_FILE) or CL_DEFAULT_TEXT
            if text ~= clLastText then clLastText = text; clPending = true end
            local addr = nil        -- changes when a map's challenge (re)appears
            for _, name in ipairs(CL_CHALLENGES) do
                local cdo = clChallenge(name)
                if cdo then addr = (addr or "") .. " " .. tostring(cdo:GetAddress()) end
            end
            if addr and addr ~= clLastAddr then clLastAddr = addr; clPending = true end
            if not clPending then return end
            -- Safe at any time: the game copies wave data when a run starts, so an edit during a run
            -- simply takes effect at the next (re)start (verified with the Rain arena).
            local chunk, err = load(text, "customlevel.lua")
            if not chunk then clWriteStatus("ERROR in customlevel.lua: " .. tostring(err)); clPending = false; return end
            local ok, s = pcall(chunk)
            if not ok or type(s) ~= "table" then clWriteStatus("ERROR in customlevel.lua: " .. tostring(s)); clPending = false; return end
            local applied, msg = clApply(s)
            if applied then
                clPending = false
                log("Custom Level settings applied: " .. msg)
                clWriteStatus("APPLIED: " .. msg .. (lastDirAddr and "  (in an arena: restart the run to use them)" or ""))
            else
                clWriteStatus("WAITING: " .. msg)
            end
        end)
    end)
    return false
end)

---------------------------------------------------------------------------
-- Open the settings window: hotkey F6, or automatically when the Custom Level challenge gets focus in the Arenas menu.
---------------------------------------------------------------------------
-- Linux (Steam Proton / Wine, 2026-12-05): the Windows window (PowerShell) can't run there, and a native Linux program can't be
-- started reliably from inside Proton's container. So on Linux the player runs tools/customlevel_linux.py outside the game.
-- Wine shows the Linux root as drive Z: and passes the Linux environment (Proton/Wine variables) through to the game.
local function clDetectLinux()
    for _, v in ipairs({ "STEAM_COMPAT_DATA_PATH", "WINEPREFIX", "WINELOADER", "WINEDLLOVERRIDES" }) do
        local val = os.getenv(v)
        if val and val ~= "" then return true end
    end
    local f = io.open("Z:/etc/os-release", "r")
    if f then f:close(); return true end
    return false
end
local CL_ON_LINUX = clDetectLinux()
local function clLinuxWindowPath()
    local tail = "/tools/customlevel_linux.py"
    local rest = modDir:match("^[Zz]:[\\/](.*)$")   -- Z:\home\... = /home/...
    if rest then return "/" .. rest:gsub("\\", "/") .. tail end
    -- other drive letters (e.g. S: = an extra Steam library): Steam/Proton passes the game's real Linux folder
    local install = os.getenv("STEAM_COMPAT_INSTALL_PATH")
    local inGame = modDir:match("[\\/](Sifu[\\/]Binaries[\\/].*)$")   -- the part below the game folder
    if install and install ~= "" and inGame then
        return install:gsub("/+$", "") .. "/" .. inGame:gsub("\\", "/") .. tail
    end
    return "<Sifu>/Sifu/Binaries/Win64/ue4ss/Mods/InfiniteArena" .. tail
end
if CL_ON_LINUX then log("Linux (Proton/Wine) detected: settings window = python3 \"" .. clLinuxWindowPath() .. "\"") end

local function clOpenWindow(why)
    if CL_ON_LINUX then
        -- a running Linux window (also when hidden / minimised) watches for this file and comes to the front
        local f = io.open(CL_REQUEST, "w")
        if f then f:write("show\n"); f:close(); clReqTime = os.time() end
        log("Settings window (" .. why .. "): asked the Linux window to show. If it isn't running, start it outside the game:"
            .. "  python3 \"" .. clLinuxWindowPath() .. "\"  (or the 'Sifu Custom Level settings' app-menu entry)")
        return
    end
    log("Opening the Custom Level settings window (" .. why .. ")")
    -- 'start' returns at once; the window itself makes sure only one copy runs
    -- -ModDir tells the window where this mod lives (Epic, Steam or any install folder; 2026-12-04)
    local win = CL_WINDOW:gsub("/", "\\")
    local dir = modDir:gsub("/", "\\")
    local ok, err = pcall(os.execute, 'start "" powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "'
        .. win .. '" -ModDir "' .. dir .. '"')
    if not ok then log("Could not open the window: " .. tostring(err)) end
end

local CL_KEY = "F6"
if Key[CL_KEY] then
    RegisterKeyBind(Key[CL_KEY], function()
        log("[" .. CL_KEY .. "] pressed")
        clOpenWindow(CL_KEY)
    end)
    log("Hotkey " .. CL_KEY .. " bound (Custom Level settings window).")
end

-- Menu event: a challenge entry widget (Bp_Arena_Challenge_Entry_C) has IsInFocus + Challenge (plain properties, safe to read).
-- Also remembers WHICH challenge was focused last, so we know a run is the Custom Level (restarts keep it).
local clWasFocused = false
local clCustomRun = false          -- true = the last challenge focused in the Arenas menu was Custom Level
LoopInGameThreadWithDelay(1000, function()
    ExecuteInGameThread(function()
        safe("customlevel focus", function()
            if lastDirAddr then clWasFocused = false; clMap.update(); return end      -- only in the menus
            local focused, anyFocused = false, false
            for _, e in ipairs(FindAllOf("Bp_Arena_Challenge_Entry_C") or {}) do
                if e:IsValid() and e.IsInFocus then
                    local c = e.Challenge
                    if c and c:IsValid() then
                        anyFocused = true
                        if c:GetFullName():find("Challenges/Custom/CustomLevel_", 1, true) then focused = true end
                        break
                    end
                end
            end
            clMap.inMenu = anyFocused
            clMap.update()
            if anyFocused then
                if clCustomRun and not focused and clPoolOrig then clSetPoolCap(clPoolOrig, "another challenge selected") end
                if focused and not clCustomRun then clPending = true end       -- re-apply (raises the pool cap again)
                clCustomRun = focused
            end
            if focused and not clWasFocused then clOpenWindow("Custom Level selected in the Arenas menu") end
            clWasFocused = focused
        end)
    end)
    return false
end)

-- Keep dead enemies (customlevel.lua KeepBodies): in a Custom Level run, every enemy's health component gets
-- m_bCanUnspawnCharacter = false, so the game doesn't remove (unspawn / return to the pool) the body after death.
-- Only a bool is written; no character data is read (reading character pointers of dying enemies crashed UE4SS before).
local clKeepLogged = nil
-- Is the loaded arena a Custom Level run? Its wave director lives in our own layout copy, so its name tells
-- (works after a mod reload or a pause-menu restart, unlike the menu-focus flag). Cached per director.
local clRunCheckAddr, clRunIsCustom = nil, false
local function clIsCustomRun()
    if not lastDirAddr then return false end
    if clRunCheckAddr ~= lastDirAddr then
        clRunCheckAddr = lastDirAddr; clRunIsCustom = false
        for _, d in ipairs(FindAllOf("AIWaveRefillDirector") or {}) do
            if d:IsValid() and d:GetAddress() == lastDirAddr then
                clRunIsCustom = d:GetFullName():find("_CustomLevel", 1, true) ~= nil
            end
        end
        log("[KeepBodies] this arena is " .. (clRunIsCustom and "a Custom Level run" or "not a Custom Level run"))
    end
    return clRunIsCustom
end
-- v2 (test 2: flipping it on ALL characters also froze the spare pooled ones visible = standing "ghosts"):
-- only flip it at the moment of death = health seen > 0, then <= 0. Pooled spares are never touched.
-- v3 (test 4, bodies stay ✅): a dead body sits in state 5 (DeathWaitingRespawn) until its death time m_iTimeRespawnNoDown (FDateTime ticks, 100 ns)
-- is 5 s old; then state 7 + the clear-away routine stands it up (= the ghost). Keep moving the death time to "now".
-- v4 (two UE4SS crashes in v3, probably touching destroyed objects around a run restart): NO object is kept between ticks.
-- Tables hold ADDRESSES only; every tick works on a fresh FindAllOf list, and only while the run's director is still alive.
local clSeenAlive = {}             -- address -> true once seen with health > 0
local clKeptAddr = {}              -- address -> true: bodies we keep (flag switched off)
local clTickRef, clTimeRef = nil, nil   -- FDateTime ticks <-> os.time() reference (set at the first kept body)
local clBodiesDir = nil
local clSumTick = 0
local clKeptAt, clFrozen = {}, {}   -- v11: address -> os.time() when kept; address -> true once its animation is frozen
local CL_FREEZE_AFTER = 3            -- seconds after death: the body has fallen; freeze its pose so the animation can't stand it up
local CL_FREEZE = false              -- v11 test 12: freezing made MORE ghosts (frozen standing, right away). Off.
-- v13: the ghosts come from blocking the removal: Sifu replaces a dead enemy with an "impostor" body copy (pose copied at 3 s,
-- shown at 4 s, character removed at 5 s = SCCoreSettings). "flag" = the old blocking method (ghosts); "impostor" = don't block,
-- (research step) just watch the impostor bodies to find what deletes them.
CL_KEEP_MODE = "impostor"
clPawnAddr = nil                     -- the player's pawn address (global: also used by the death hook below)
local function clResetBodies() clSeenAlive = {}; clKeptAddr = {}; clKeptAt = {}; clFrozen = {}; clTickRef = nil; clTimeRef = nil end
-- Freeze / unfreeze a body's pose: its skeletal mesh (ACharacter.Mesh) stops ticking = no more animation.
local function clSetPoseFrozen(h, frozen)
    local owner = h:GetOuter()
    if not (owner and owner:IsValid()) then return false end
    local mesh = owner.Mesh
    if not (mesh and mesh:IsValid()) then return false end
    local ok = pcall(function() mesh:SetComponentTickEnabled(not frozen) end)
    return ok
end
-- Crash research (12:23 idle crash): the last step reached is written to a file, so after a crash we know where it died.
local CL_TRACE = modDir .. "/keepbodies_trace.txt"
local function clTrace(step)
    local f = io.open(CL_TRACE, "w")
    if f then f:write(os.date("%H:%M:%S") .. " " .. step .. "\n"); f:close() end
end
local function clDirectorAlive()
    for _, d in ipairs(FindAllOf("AIWaveRefillDirector") or {}) do
        if d:IsValid() and d:GetAddress() == lastDirAddr then return true end
    end
    return false
end
-- v9: once a second instead of every 250 ms (a quarter of the work; still far inside the 5 s deadline).
LoopInGameThreadWithDelay(1000, function()
    ExecuteInGameThread(function()
        clTrace("start")
        safe("customlevel keep bodies", function()
            if not lastDirAddr then clResetBodies(); clKeepLogged = nil; clBodiesDir = nil; return end
            if clBodiesDir ~= lastDirAddr then clBodiesDir = lastDirAddr; clResetBodies() end   -- new run (also pause-menu restart)
            if not clDirectorAlive() then clResetBodies(); return end                            -- level loading / unloading
            local keepOn = clKeepBodies and clIsCustomRun() and CL_KEEP_MODE == "flag"
            if not keepOn and not next(clKeptAddr) then return end
            local pawnAddr = nil
            if keepOn then
                local pc = FindFirstOf("PlayerController")
                local pawn = (pc and pc:IsValid()) and pc.Pawn or nil
                pawnAddr = (pawn and pawn:IsValid()) and pawn:GetAddress() or nil
                clPawnAddr = pawnAddr
                if not pawnAddr then return end
            end
            local n, restored = 0, 0
            clSumTick = clSumTick + 1
            local summary = keepOn and clSumTick % 5 == 0      -- every 5 s: kept bodies by down state
            local byState = {}
            clTrace("FindAllOf health")
            local comps = FindAllOf("CharacterHealthComponent") or {}
            clTrace("scan " .. #comps .. " components")
            for _, h in ipairs(comps) do
                if h:IsValid() then
                    local a = h:GetAddress()
                    if keepOn then
                        if h.m_fHealth > 0 then
                            clSeenAlive[a] = true
                            if clKeptAddr[a] then clKeptAddr[a] = nil; h.m_bCanUnspawnCharacter = true end   -- reused: normal again
                            if clFrozen[a] then clFrozen[a] = nil; clSetPoseFrozen(h, false); log("[KeepBodies] body reused: animation unfrozen") end
                            -- (v8's "hp > 0 + flag off = ghost -> hide" rule is REMOVED: test 9 on a fresh game start hid 35
                            -- normal characters at the run start; the game itself keeps the flag off on some of them.)
                        elseif clSeenAlive[a] then
                            clSeenAlive[a] = nil
                            local owner = h:GetOuter()
                            if h.m_bCanUnspawnCharacter and not (owner and owner:IsValid() and owner:GetAddress() == pawnAddr) then
                                h.m_bCanUnspawnCharacter = false
                                clKeptAddr[a] = true; clKeptAt[a] = os.time(); n = n + 1
                                -- research (user: "killed while lying on the floor -> ghost"): ask the character if it's down
                                local okD, isDown = pcall(function() return owner:BPF_IsDown() end)
                                local okG, getUpDone = pcall(function() return owner:BPF_IsGetUpDone() end)
                                log("[KeepBodies] death: first state " .. tostring(h.m_eDownState) .. " down=" .. tostring(h.m_bIsDown)
                                    .. " BPF_IsDown=" .. (okD and tostring(isDown) or "err") .. " GetUpDone=" .. (okG and tostring(getUpDone) or "err"))
                            end
                        end
                        -- (v7's orphan sweep is REMOVED too: the game keeps the flag off on some characters by itself, so
                        -- "flag off + not ours" doesn't mean a leftover body. Only bodies we saw die are ever touched.)
                        -- a kept body that reached state 9 (None) was reset by the game = a standing "ghost" (test 7: these are
                        -- exactly the ghosts, about 3 in 16 deaths). Releasing the flag didn't make the game remove it, so hide the
                        -- character ourselves: it vanishes like in normal Sifu.
                        if clKeptAddr[a] and h.m_eDownState == 9 then
                            h.m_bCanUnspawnCharacter = true; clKeptAddr[a] = nil
                            local owner = h:GetOuter()
                            if owner and owner:IsValid() then
                                local ok, err = pcall(function() owner:SetActorHiddenInGame(true) end)
                                log("[KeepBodies] a body reached state 9 (reset, would be a ghost): " ..
                                    (ok and "hidden" or ("hide failed: " .. tostring(err))))
                            end
                        end
                        -- v11 (test 11, clean start: about 2 in 10 bodies still stood up as ghosts while held in state 5; the
                        -- death animation seems to blend back to idle): freeze the pose once the body has fallen.
                        if CL_FREEZE and clKeptAddr[a] and not clFrozen[a] and os.time() - (clKeptAt[a] or 0) >= CL_FREEZE_AFTER then
                            clFrozen[a] = true
                            log("[KeepBodies] body pose frozen: " .. (clSetPoseFrozen(h, true) and "ok" or "failed"))
                        end
                        if clKeptAddr[a] and h.m_eDownState == 5 then
                            if not clTickRef then clTickRef, clTimeRef = h.m_iTimeRespawnNoDown, os.time() end
                            h.m_iTimeRespawnNoDown = clTickRef + (os.time() - clTimeRef + 2) * 10000000
                        end
                        if summary and clKeptAddr[a] then
                            local k = "state" .. tostring(h.m_eDownState) .. (h.m_bCanUnspawnCharacter and "+canUnspawn" or "")
                            byState[k] = (byState[k] or 0) + 1
                        end
                    elseif clKeptAddr[a] then                       -- box unticked: back to normal
                        h.m_bCanUnspawnCharacter = true; restored = restored + 1
                        if clFrozen[a] then clFrozen[a] = nil; clSetPoseFrozen(h, false) end
                    end
                end
            end
            if n > 0 then vlog("[KeepBodies] kept " .. n .. " body(s)") end
            if summary then
                local parts = {}
                for k, v in pairs(byState) do table.insert(parts, k .. "=" .. v) end
                local kept = 0; for _ in pairs(clKeptAddr) do kept = kept + 1 end
                log("[KeepBodies] summary: " .. kept .. " kept (" .. table.concat(parts, " ") .. ")")
            end
            if keepOn and clKeepLogged ~= lastDirAddr then clKeepLogged = lastDirAddr; log("[KeepBodies] ON for this Custom Level run") end
            if not keepOn then clKeptAddr = {}; log("[KeepBodies] OFF: restored unspawn on " .. restored .. " enemies") end
        end)
        clTrace("end (idle between checks)")
    end)
    return false
end)

-- v12: switch the removal off AT THE MOMENT OF DEATH. The loop above notices a death up to 1 s late; by then the game may
-- already have started its removal (pose reset, collision off) = a standing ghost (test 12: ghosts stand up "right away").
-- v14 Keep dead enemies: a dead enemy becomes an "impostor" body copy (lying, moaning). Test 13: the game keeps them all
-- (120+) but only SHOWS about 10; older ones get hidden. So: every impostor we've seen shown in this run is shown again
-- (BPF_Show) whenever it becomes hidden. Addresses only, nothing kept between ticks.
local clImpShown, clImpDir, clImpTick, clImpReshown = {}, nil, 0, 0
CL_IMP_FADE = 1000000            -- seconds (about 11 days)
clImpFadeOrig = nil
local clImpLast = ""
LoopInGameThreadWithDelay(1000, function()
    ExecuteInGameThread(function()
        safe("keep bodies (impostors)", function()
            if not lastDirAddr then clImpShown = {}; clImpDir = nil; return end
            if clImpDir ~= lastDirAddr then clImpDir = lastDirAddr; clImpShown = {}; clImpReshown = 0 end
            if not (clKeepBodies and clIsCustomRun()) then
                if clImpFadeOrig then                         -- box unticked / not a Custom Level run: normal fade again
                    for _, imp in ipairs(FindAllOf("SCCharacterImpostor") or {}) do
                        if imp:IsValid() then pcall(function() imp.ImpostorFadeTime = clImpFadeOrig end) end
                    end
                    log("[KeepBodies] impostor fade time restored to " .. tostring(clImpFadeOrig)); clImpFadeOrig = nil
                end
                return
            end
            clImpTick = clImpTick + 1
            local all, hidden, reshown = 0, 0, 0
            for _, imp in ipairs(FindAllOf("SCCharacterImpostor") or {}) do
                if imp:IsValid() then
                    all = all + 1
                    local a = imp:GetAddress()
                    -- v15: test 14: BPF_Show didn't help (the game re-hid them ~14x/s). On the display limit the blueprint
                    -- (BP_AICharacterImpostor_C: BPE_OnHideDueToDisplayLimit -> TriggerFade) FADES the body over ImpostorFadeTime,
                    -- then hides it. A huge fade time = the fade never gets anywhere.
                    local okF, ft = pcall(function() return imp.ImpostorFadeTime end)
                    if okF and type(ft) == "number" and ft < CL_IMP_FADE then
                        if not clImpFadeOrig then clImpFadeOrig = ft; log("[KeepBodies] original impostor fade time = " .. tostring(ft)) end
                        pcall(function() imp.ImpostorFadeTime = CL_IMP_FADE end); reshown = reshown + 1
                    end
                    local ok, hd = pcall(function() return imp.bHidden end)
                    if ok and hd == false then clImpShown[a] = true
                    elseif ok and hd == true and not clImpShown[a] then hidden = hidden + 1 end
                end
            end
            clImpReshown = clImpReshown + reshown
            if clImpTick % 5 == 0 then
                local kept = 0; for _ in pairs(clImpShown) do kept = kept + 1 end
                local line = "bodies seen: " .. kept .. " (impostors " .. all .. ", unused " .. hidden .. ", fade time set on "
                    .. clImpReshown .. "), kills " .. tostring(state.kills)
                if line ~= clImpLast then clImpLast = line; log("[KeepBodies] " .. line) end
            end
        end)
    end)
    return false
end)

-- Scoring (Phase 3d, 2026-11-28): run tracker for the overlay. Every 1 s in a Custom Level run:
--   survival time = game time (GameplayStatics:GetTimeSeconds, stops while paused) counted only while the player is alive,
--   kills = the kill hook's counter, style = Sifu's own UPlayerScoringComponent score (research: stayed 0 so far).
-- The numbers freeze when the run ends (player dead / back in the menu) and are kept as "last run" for the overlay.
clRun = { dir = nil, time = 0, kills = 0, style = "-", active = false, lastGT = nil }
local scLast = ""
local scGS = nil
local function scGameTime()
    -- (crash 00:26: calls removed: GameplayStatics:GetTimeSeconds gave 0 anyway. Only property reads here.)
    -- the game state's world time (a property; it stops while the game is paused)
    local gs = FindFirstOf("GameStateBase")
    if gs and gs:IsValid() then
        local ok2, t2 = pcall(function() return gs.ReplicatedWorldTimeSeconds end)
        if ok2 and type(t2) == "number" and t2 > 0 then return t2, "GameState" end
    end
    return os.time(), "clock"                        -- last resort: wall clock (doesn't stop on pause)
end
LoopInGameThreadWithDelay(1000, function()
    ExecuteInGameThread(function()
        safe("run tracker", function()
            if not (lastDirAddr and clIsCustomRun()) then clRun.active = false; return end
            local pc = FindFirstOf("PlayerController")
            local pawn = (pc and pc:IsValid()) and pc.Pawn or nil
            clPawnAddr = (pawn and pawn:IsValid()) and pawn:GetAddress() or nil
            if not clPawnAddr then return end
            if clRun.dir ~= lastDirAddr then                                  -- a new run: start from zero
                clRun.dir = lastDirAddr; clRun.time = 0; clRun.kills = 0; clRun.style = "-"; clRun.lastGT = nil
                log("[Score] new Custom Level run: timer started")
            end
            local hp = nil
            for _, h in ipairs(FindAllOf("CharacterHealthComponent") or {}) do
                if h:IsValid() then
                    local o = h:GetOuter()
                    if o and o:IsValid() and o:GetAddress() == clPawnAddr then hp = h.m_fHealth end
                end
            end
            local gt, src = scGameTime()
            if src ~= clRun.src then clRun.src = src; clRun.lastGT = nil; log("[Score] timer source: " .. tostring(src)) end
            local alive = hp ~= nil and hp > 0
            if gt and clRun.lastGT and alive and gt > clRun.lastGT then clRun.time = clRun.time + (gt - clRun.lastGT) end
            clRun.lastGT = gt
            clRun.kills = state.kills
            clRun.active = alive
            -- style score research: Sifu's scoring component, switched on once per run.
            -- Function calls on the player's components only while the player is alive (not during death / level change).
            for _, c in ipairs(alive and FindAllOf("PlayerScoringComponent") or {}) do
                if c:IsValid() then
                    local o = c:GetOuter()
                    if o and o:IsValid() and o:GetAddress() == clPawnAddr then
                        if scActiveDir ~= lastDirAddr then
                            scActiveDir = lastDirAddr
                            local okA = pcall(function() c:BPF_SetScoringActive(true) end)
                            log("[Score] scoring component found; BPF_SetScoringActive(true): " .. (okA and "ok" or "failed"))
                        end
                        local ok1, v1 = pcall(function() return c:BPF_GetCurrentScore() end)
                        if ok1 and type(v1) == "number" and v1 > 0 then clRun.style = tostring(math.floor(v1)) end
                    end
                end
            end
            local line = string.format("time=%.0f s kills=%d style=%s alive=%s gameTime=%s", clRun.time, clRun.kills,
                clRun.style, tostring(alive), tostring(gt))
            if line:gsub("gameTime=%S+", "") ~= scLast then scLast = line:gsub("gameTime=%S+", ""); vlog("[Score] " .. line) end
        end)
    end)
    return false
end)


-- Scoring research 2: global XP stayed 0 in an arena run. Do the per-attack XP functions still run? Log the first 40 calls.
scHookCount = 0
for _, fn in ipairs({ "BPF_AddPendingAttackXP", "BPF_AddAttackXP", "BPF_AddGlobalXP" }) do
    tryHook("/Script/Sifu.StatsComponent:" .. fn, function(self, a1, a2, a3, a4)
        if scHookCount >= 40 then return end
        scHookCount = scHookCount + 1
        local vals = {}
        for _, p in ipairs({ a1, a2, a3, a4 }) do
            local ok, v = pcall(function() local x = p:get(); if type(x) == "userdata" then return x:GetFullName() end; return x end)
            table.insert(vals, ok and tostring(v) or "?")
        end
        log("[Score] " .. fn .. "(" .. table.concat(vals, ", ") .. ")")
    end)
end

-- (Hooking CharacterHealthComponent:OnDownStateChanged failed: it's only a delegate, no UFunction.)
-- So: the kill hook (AIWaveRefillDirector:OnAIDownDetected, reliable, fires at the kill) calls this right away.
clOnKill = function()
    if not (CL_KEEP_MODE == "flag" and clKeepBodies and lastDirAddr and clPawnAddr and clIsCustomRun()) then return end
    local n = 0
    for _, h in ipairs(FindAllOf("CharacterHealthComponent") or {}) do
        if h:IsValid() then
            local a = h:GetAddress()
            if clSeenAlive[a] and not clKeptAddr[a] and h.m_fHealth <= 0 and h.m_bCanUnspawnCharacter then
                local owner = h:GetOuter()
                if owner and owner:IsValid() and owner:GetAddress() ~= clPawnAddr then
                    h.m_bCanUnspawnCharacter = false
                    clKeptAddr[a] = true; clKeptAt[a] = os.time(); clSeenAlive[a] = nil; n = n + 1
                    log("[KeepBodies] kill hook: kept a body at the kill (state " .. tostring(h.m_eDownState) .. ")")
                end
            end
        end
    end
    if n == 0 then log("[KeepBodies] kill hook: no new dead body found yet (the 1 s loop will catch it)") end
end

-- No opening fight in the Custom Level: the CHAL04A layout has placed fights (AISituationActor) that spawn by themselves
-- at the start of a run. In a Custom Level run, unspawn them during the first 15 s (only actors of that layout).
local CL_LAYOUT = "Arena_TheDanceFloor_CHAL04A"
local clRunDir, clRunStart, clUnspawned = nil, 0, {}
LoopInGameThreadWithDelay(1000, function()
    ExecuteInGameThread(function()
        safe("customlevel no opening fight", function()
            if not lastDirAddr then clRunDir = nil; return end
            if lastDirAddr ~= clRunDir then clRunDir = lastDirAddr; clRunStart = os.clock(); clUnspawned = {} end
            do return end   -- DISABLED 2026-11-26: didn't remove the opening fight, and a run crashed (PhysX) with it on
            if not clCustomRun or os.clock() - clRunStart > 15 then return end
            for _, sit in ipairs(FindAllOf("AISituationActor") or {}) do
                if sit:IsValid() then
                    local name = sit:GetFullName()
                    if name:find(CL_LAYOUT, 1, true) and not name:find("Default__", 1, true) then
                        sit:BPF_UnSpawnSituation()
                        local a = sit:GetAddress()
                        if not clUnspawned[a] then
                            clUnspawned[a] = true
                            log("Custom Level: removed the placed fight " .. sit:GetFName():ToString())
                        end
                    end
                end
            end
        end)
    end)
    return false
end)

-- Stronger variants, part 2 (see clWriteTierSlots): keep the slots written (the game may reload the table), and at the start of each
-- Custom Level run close the slots of BigGuy tiers on the spawn points where the game doesn't allow BigGuys (mask bit 4 missing).
-- No object is kept between ticks.
do
    -- TEMPORARY log of every enemy type (remove once the stronger enemies are confirmed). Per spawn point address:
    -- scen = scenario of the enemy it has out, down = that enemy was beaten. Only spawn points are read, never characters.
    local dir, scen, down, lastAlive, counted = nil, {}, {}, "", false
    local function scenName(sp)
        local sc = sp.m_SpawnParams.m_PhaseScenarios
        local n = (sc and sc:IsValid()) and sc:GetFName():ToString() or "unknown"
        return (n:gsub("_Scenario_Arena", " "):gsub("_Scenario_", " "))
    end
    -- called by the kill hook with the spawn point the beaten enemy came from
    clLogKill = function(sp)
        if not (sp and sp:IsValid()) or not lastDirAddr or not clIsCustomRun() then return end
        local a = sp:GetAddress()
        log("[Tiers] beaten: " .. (scen[a] or scenName(sp)) .. " from " .. sp:GetFName():ToString())
        if scen[a] then down[a] = true end
    end
    LoopInGameThreadWithDelay(1000, function()
        safe("tier slots", function()
            if next(clSlotKey) then clWriteTierSlots() end
            if not lastDirAddr or not clIsCustomRun() then return end
            local newRun = dir ~= lastDirAddr
            if newRun then dir, scen, down, lastAlive, counted = lastDirAddr, {}, {}, "", false end
            local closed, alive, total = 0, {}, 0
            for _, sp in ipairs(FindAllOf("AIWaveSpawner") or {}) do
                if sp:IsValid() and not sp:GetFullName():find("Default__", 1, true) then
                    if newRun and clBigGuySlots ~= 0 then
                        local m = sp.m_iArchetypesMask
                        if m & (1 << 4) == 0 and m & clBigGuySlots ~= 0 then
                            sp.m_iArchetypesMask = m & ~clBigGuySlots; closed = closed + 1
                        end
                    end
                    local a = sp:GetAddress()
                    -- a wave spawn point gets its scenario when the wave gives it an enemy (BPF_HasSpawnedAI stays false on them,
                    -- checked 2026-12-25). Misses one case: the same kind again from the same spawn point.
                    local n = scenName(sp)
                    if n ~= "unknown" then
                        if not scen[a] or (down[a] and scen[a] ~= n) then
                            scen[a], down[a] = n, nil
                            log("[Tiers] sent out: " .. n .. " from " .. sp:GetFName():ToString())
                        end
                        if not down[a] then alive[scen[a]] = (alive[scen[a]] or 0) + 1; total = total + 1 end
                    else scen[a], down[a] = nil, nil end
                end
            end
            local parts = {}
            for n, c in pairs(alive) do table.insert(parts, c .. " " .. n) end
            table.sort(parts)
            local line = total .. " (" .. table.concat(parts, ", ") .. ")"
            if line ~= lastAlive then lastAlive = line; log("[Tiers] alive now: " .. line) end
            if total > 0 and not counted then       -- how many characters the arena prepared (memory); counts only, reads nothing from them
                counted = true
                log("[Tiers] characters prepared by the arena: " .. #(FindAllOf("CharacterHealthComponent") or {}))
            end
            if closed > 0 then log("[Tiers] BigGuy tiers kept off " .. closed .. " spawn points without BigGuys") end
        end)
        return false
    end)
end
