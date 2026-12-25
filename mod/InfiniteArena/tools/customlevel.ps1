# Sifu Custom Level - settings window (v1.1).
# Apply writes ...\Mods\InfiniteArena\customlevel.lua; the mod applies it within 2 s (used at the next run start / restart).
# Shows the mod's answer from customlevel_status.txt (APPLIED / WAITING / ERROR).
# -ModDir: the mod's folder. The mod passes it when it opens the window (F6), so Epic, Steam and any install folder work.
# Started by hand (customlevel.bat next to this file) without it, the folder above this script's own folder is used
# (this file lives in Mods\InfiniteArena\tools\).
param([string]$ModDir = (Split-Path -Parent $PSScriptRoot))
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# only one window at a time (F6 / the menu event may ask again while it's open)
$created = $false
$mutex = New-Object System.Threading.Mutex($true, "SifuCustomLevelSettingsWindow", [ref]$created)
if (-not $created) { exit }

$modDir     = $ModDir   # (PowerShell names ignore case: the same variable as the parameter above)
$settings   = Join-Path $modDir "customlevel.lua"
$statusFile = Join-Path $modDir "customlevel_status.txt"
$types      = @("Servant", "Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple")
# stronger variants (2026-12-19): every type except the Servant has an Adv and a mini-boss version. Saved per mode:
# AdvPct / MiniPct = % of that type, AdvNum / MiniNum = their own numbers, next to Exact = the regular ones. The mod can use 5 of them at once.
$tierTypes  = @("Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple")
$tierTables = @("AdvPct", "MiniPct", "AdvNum", "MiniNum")
$maxTiers   = 5
# bosses (2026-12-25): name in the file -> name on screen. All of them fight at once. Each boss kind uses one of the same 5 places as the
# Adv / mini-boss kinds.
$bossList   = @("Fajar", "Sean", "Kuroki", "Fengjie", "Yang")
$bossText   = @{ Fajar = "Fajar"; Sean = "Sean"; Kuroki = "Kuroki"; Fengjie = "Jinfeng"; Yang = "Yang" }
$maxBosses  = 60          # spawn points: club 60, the Rain 72
# maps (2026-12-25): name in the file -> name on screen. The one Custom Level slot in the Arenas menu opens the chosen map.
$mapList    = @("club", "rain")
$mapText    = @{ club = "The Club"; rain = "The Rain" }
$weaponList = @("Bottle", "WoodenStick", "WoodBat", "BoStaff", "MetalBat", "Knife", "Machete")
$weaponText = @{ Bottle = "Bottle"; WoodenStick = "Wooden stick"; WoodBat = "Wooden bat"; BoStaff = "Bo staff"; MetalBat = "Metal bat"; Knife = "Knife (kodachi)"; Machete = "Machete" }
$defaults   = @{ Infinite = $true; Count = 50; MaxAtOnce = 8; Weapons = $true; KeepBodies = $false; MixMode = "percent";
                 Mix = @{ Servant = 40; Grunt = 25; Flashkick = 15; BigGuy = 10; Bodyguard = 10; Firedisciple = 0 };
                 Exact = @{ Servant = 4; Grunt = 2; Flashkick = 1; BigGuy = 1; Bodyguard = 0; Firedisciple = 0 };
                 WeaponMix = @{ Bottle = 15; WoodenStick = 15; WoodBat = 15; BoStaff = 15; MetalBat = 15; Knife = 15; Machete = 10 } }
$defaults.Map = "club"; $defaults.BossMode = $false; $defaults.BossStyle = "full"; $defaults.BossJoin = $false; $defaults.Bosses = @{}
foreach ($b in $bossList) { $defaults.Bosses[$b] = 0 }
foreach ($k in $tierTables) { $defaults[$k] = @{}; foreach ($t in $tierTypes) { $defaults[$k][$t] = 0 } }

# ---------- read current settings (simple patterns; the file is written by this window) ----------
function Read-Settings {
    $s = @{ Infinite = $defaults.Infinite; Count = $defaults.Count; MaxAtOnce = $defaults.MaxAtOnce; Weapons = $defaults.Weapons; KeepBodies = $defaults.KeepBodies;
            MixMode = $defaults.MixMode; Mix = @{}; Exact = @{}; WeaponMix = @{} }
    foreach ($t in $types) { $s.Mix[$t] = $defaults.Mix[$t]; $s.Exact[$t] = $defaults.Exact[$t] }
    foreach ($w in $weaponList) { $s.WeaponMix[$w] = $defaults.WeaponMix[$w] }
    foreach ($k in $tierTables) { $s[$k] = @{}; foreach ($t in $tierTypes) { $s[$k][$t] = 0 } }
    $s.Map = "club"; $s.BossMode = $false; $s.BossStyle = "full"; $s.BossJoin = $false; $s.Bosses = @{}
    foreach ($b in $bossList) { $s.Bosses[$b] = 0 }
    if (Test-Path $settings) {
        $txt = Get-Content $settings -Raw
        if ($txt -match '(?m)^\s*Infinite\s*=\s*(true|false)')  { $s.Infinite  = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^\s*Count\s*=\s*(\d+)')            { $s.Count     = [int]$Matches[1] }
        if ($txt -match '(?m)^\s*MaxAtOnce\s*=\s*(\d+)')        { $s.MaxAtOnce = [int]$Matches[1] }
        if ($txt -match '(?m)^\s*Weapons\s*=\s*(true|false)')   { $s.Weapons   = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^\s*KeepBodies\s*=\s*(true|false)') { $s.KeepBodies = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^\s*MixMode\s*=\s*"(percent|exact)"') { $s.MixMode = $Matches[1] }
        if ($txt -match '(?m)^\s*Map\s*=\s*"(\w+)"' -and $mapList -contains $Matches[1]) { $s.Map = $Matches[1] }
        if ($txt -match '(?m)^[^-\r\n]*\bBossMode\s*=\s*(true|false)')  { $s.BossMode = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^[^-\r\n]*\bBossJoin\s*=\s*(true|false)')  { $s.BossJoin = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^[^-\r\n]*\bBossStyle\s*=\s*"(full|single)"') { $s.BossStyle = $Matches[1] }
        if ($txt -match '(?ms)^\s*Bosses\s*=\s*\{([^}]*)\}') {
            $bossTxt = $Matches[1]
            foreach ($b in $bossList) { if ($bossTxt -match "\b$b\s*=\s*(\d+)") { $s.Bosses[$b] = [int]$Matches[1] } }
        }
        # the type names appear in both Mix and Exact: read each table's own block
        $mixTxt = $txt; $exactTxt = ""
        if ($txt -match '(?ms)^\s*Mix\s*=\s*\{([^}]*)\}')   { $mixTxt = $Matches[1] }
        if ($txt -match '(?ms)^\s*Exact\s*=\s*\{([^}]*)\}') { $exactTxt = $Matches[1] }
        foreach ($t in $types) {
            if ($mixTxt -match "(?m)^\s*$t\s*=\s*(\d+)")   { $s.Mix[$t] = [int]$Matches[1] }
            if ($exactTxt -match "(?m)^\s*$t\s*=\s*(\d+)") { $s.Exact[$t] = [int]$Matches[1] }
        }
        foreach ($k in $tierTables) {
            if ($txt -match "(?ms)^\s*$k\s*=\s*\{([^}]*)\}") {
                $tierTxt = $Matches[1]
                foreach ($t in $tierTypes) { if ($tierTxt -match "(?m)^\s*$t\s*=\s*(\d+)") { $s[$k][$t] = [int]$Matches[1] } }
            }
        }
        foreach ($w in $weaponList) { if ($txt -match "(?m)^\s*$w\s*=\s*(\d+)") { $s.WeaponMix[$w] = [int]$Matches[1] } }
    }
    return $s
}

# ---------- UI ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Sifu - Custom Level settings"
$form.ClientSize = New-Object System.Drawing.Size(700, 886)
$form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false
$form.StartPosition = "CenterScreen"
$form.TopMost = $true            # stay above the game (borderless / windowed mode)
$font = New-Object System.Drawing.Font("Segoe UI", 10)
$bold = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Font = $font

# the map, above the tabs
$lblMap = New-Object System.Windows.Forms.Label
$lblMap.Text = "MAP"; $lblMap.Font = $bold; $lblMap.Location = New-Object System.Drawing.Point(23, 12); $lblMap.Size = New-Object System.Drawing.Size(50, 24)
$cmbMap = New-Object System.Windows.Forms.ComboBox
$cmbMap.DropDownStyle = "DropDownList"; $cmbMap.Location = New-Object System.Drawing.Point(75, 8); $cmbMap.Size = New-Object System.Drawing.Size(160, 26)
foreach ($m in $mapList) { [void]$cmbMap.Items.Add($mapText[$m]) }
$lblMapHint = New-Object System.Windows.Forms.Label
$lblMapHint.Text = "for the Custom Level slot in the Arenas menu"; $lblMapHint.ForeColor = [System.Drawing.Color]::Gray
$lblMapHint.Location = New-Object System.Drawing.Point(245, 12); $lblMapHint.Size = New-Object System.Drawing.Size(430, 24)
$form.Controls.Add($lblMap); $form.Controls.Add($cmbMap); $form.Controls.Add($lblMapHint)

# two tabs; every control below goes on $page (the tab being built)
$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Location = New-Object System.Drawing.Point(4, 40); $tabs.Size = New-Object System.Drawing.Size(692, 745)
$tabEnemies = New-Object System.Windows.Forms.TabPage; $tabEnemies.Text = "Enemies"
$tabBosses  = New-Object System.Windows.Forms.TabPage; $tabBosses.Text  = "Bosses"
foreach ($p in @($tabEnemies, $tabBosses)) { $p.BackColor = [System.Drawing.SystemColors]::Control; $tabs.TabPages.Add($p) }
$form.Controls.Add($tabs)
$page = $tabEnemies

function Add-Label($text, $x, $y, $w = 200, $f = $font) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point($x, $y); $l.Size = New-Object System.Drawing.Size($w, 24); $l.Font = $f
    $page.Controls.Add($l); return $l
}
# one slider row with a live % label; returns @(trackbar, label)
function Add-Bar($text, $y) {
    Add-Label $text 20 ($y + 6) 100 | Out-Null
    $tb = New-Object System.Windows.Forms.TrackBar
    $tb.Minimum = 0; $tb.Maximum = 100; $tb.TickFrequency = 10; $tb.SmallChange = 5; $tb.LargeChange = 10
    $tb.Location = New-Object System.Drawing.Point(120, $y); $tb.Size = New-Object System.Drawing.Size(250, 45)
    $page.Controls.Add($tb)
    return @($tb, (Add-Label "" 375 ($y + 6) 70))
}

Add-Label "ENEMY COUNT" 15 12 200 $bold | Out-Null
$chkInf = New-Object System.Windows.Forms.CheckBox
$chkInf.Text = "Infinite"; $chkInf.Location = New-Object System.Drawing.Point(20, 38); $chkInf.Size = New-Object System.Drawing.Size(90, 26)
$page.Controls.Add($chkInf)
Add-Label "or exactly" 120 41 75 | Out-Null
$numCount = New-Object System.Windows.Forms.NumericUpDown
$numCount.Minimum = 1; $numCount.Maximum = 999; $numCount.Location = New-Object System.Drawing.Point(198, 38); $numCount.Size = New-Object System.Drawing.Size(70, 26)
$page.Controls.Add($numCount)
$lblCountHint = Add-Label "enemies (then the arena ends)" 275 41 300

Add-Label "FIGHTING AT ONCE" 15 80 160 $bold | Out-Null
$numMax = New-Object System.Windows.Forms.NumericUpDown
$numMax.Minimum = 1; $numMax.Maximum = 999; $numMax.Location = New-Object System.Drawing.Point(175, 78); $numMax.Size = New-Object System.Drawing.Size(70, 26)
$page.Controls.Add($numMax)
$lblMaxHint = Add-Label "enemies (at least 1)" 252 80 200

Add-Label "ENEMY MIX" 15 120 100 $bold | Out-Null
# switches the mix between % sliders and exact numbers per type (2026-12-17)
$btnMode = New-Object System.Windows.Forms.Button
$btnMode.Location = New-Object System.Drawing.Point(250, 115); $btnMode.Size = New-Object System.Drawing.Size(195, 27)
$page.Controls.Add($btnMode)
$script:mixMode = "percent"
$bars = @{}; $pctLabels = @{}; $nums = @{}
$lblReg  = Add-Label "Regular" 123 119 90 $bold
$lblAdv  = Add-Label "Adv" 460 119 75 $bold
$lblMini = Add-Label "Mini-boss" 537 119 90 $bold
$regLabels = @{}      # percent mode: what is left over for regular ones ("65% regular")
$tierBoxes = @{}      # "<table>|<type>" -> box; the % pair and the number pair sit on the same spot, one pair is shown
$y = 145
foreach ($t in $types) {
    $r = Add-Bar $t $y; $bars[$t] = $r[0]; $pctLabels[$t] = $r[1]
    $n = New-Object System.Windows.Forms.NumericUpDown
    $n.Minimum = 0; $n.Maximum = 999; $n.Location = New-Object System.Drawing.Point(125, ($y + 4)); $n.Size = New-Object System.Drawing.Size(70, 26)
    $n.Visible = $false
    $page.Controls.Add($n); $nums[$t] = $n
    if ($tierTypes -contains $t) {
        $regLabels[$t] = Add-Label "" 607 ($y + 6) 90
        $regLabels[$t].ForeColor = [System.Drawing.Color]::Gray
        foreach ($k in $tierTables) {
            $b = New-Object System.Windows.Forms.NumericUpDown
            $b.Minimum = 0
            if ($k -like "*Pct") { $b.Maximum = 100; $b.Increment = 5 } else { $b.Maximum = 999 }
            if ($k -like "Adv*") { $bx = 462 } else { $bx = 540 }
            $b.Location = New-Object System.Drawing.Point($bx, ($y + 4)); $b.Size = New-Object System.Drawing.Size(60, 26)
            $b.Visible = $k -like "*Pct"
            $page.Controls.Add($b); $tierBoxes["$k|$t"] = $b
        }
    }
    $y += 38
}

$y += 8
Add-Label "WEAPONS" 15 $y 90 $bold | Out-Null
$chkWeap = New-Object System.Windows.Forms.CheckBox
$chkWeap.Text = "On (only enemies that use them in the game)"
$chkWeap.Location = New-Object System.Drawing.Point(110, ($y - 2)); $chkWeap.Size = New-Object System.Drawing.Size(340, 26)
$page.Controls.Add($chkWeap)
$y += 27
$wbars = @{}; $wpctLabels = @{}
foreach ($w in $weaponList) { $r = Add-Bar $weaponText[$w] $y; $wbars[$w] = $r[0]; $wpctLabels[$w] = $r[1]; $y += 38 }

Add-Label "OTHER" 15 ($y + 4) 70 $bold | Out-Null
$chkKeep = New-Object System.Windows.Forms.CheckBox
$chkKeep.Text = "Keep dead enemies (bodies stay in the level)"
$chkKeep.Location = New-Object System.Drawing.Point(110, ($y + 2)); $chkKeep.Size = New-Object System.Drawing.Size(340, 26)
$page.Controls.Add($chkKeep)
$y += 34

# ---------- Bosses tab ----------
$page = $tabBosses
$chkBoss = New-Object System.Windows.Forms.CheckBox
$chkBoss.Text = "BOSS MODE"; $chkBoss.Font = $bold
$chkBoss.Location = New-Object System.Drawing.Point(18, 12); $chkBoss.Size = New-Object System.Drawing.Size(115, 26)
$page.Controls.Add($chkBoss)
Add-Label "fight the bosses below (off = only the Enemies tab counts)" 135 15 450 | Out-Null

Add-Label "BOSSES" 15 55 200 $bold | Out-Null
$bossNums = @{}
$by = 82
foreach ($b in $bossList) {
    Add-Label $bossText[$b] 20 ($by + 2) 100 | Out-Null
    $n = New-Object System.Windows.Forms.NumericUpDown
    $n.Minimum = 0; $n.Maximum = $maxBosses; $n.Location = New-Object System.Drawing.Point(125, $by); $n.Size = New-Object System.Drawing.Size(70, 26)
    $page.Controls.Add($n); $bossNums[$b] = $n
    $by += 34
}
$lblBossSum = Add-Label "" 20 ($by + 2) 600
$by += 42

Add-Label "FIGHT" 15 $by 100 $bold | Out-Null
$radFull = New-Object System.Windows.Forms.RadioButton
$radFull.Text = "Full fight (2 phases)"; $radFull.Location = New-Object System.Drawing.Point(125, ($by - 2)); $radFull.Size = New-Object System.Drawing.Size(180, 26)
$radSingle = New-Object System.Windows.Forms.RadioButton
$radSingle.Text = "One phase"; $radSingle.Location = New-Object System.Drawing.Point(310, ($by - 2)); $radSingle.Size = New-Object System.Drawing.Size(120, 26)
$page.Controls.Add($radFull); $page.Controls.Add($radSingle)
$by += 38
# the same setting as "Infinite" on the Enemies tab: the two boxes follow each other
$chkBossInf = New-Object System.Windows.Forms.CheckBox
$chkBossInf.Text = "Infinite: a beaten boss is replaced by a new one (same setting as on the Enemies tab)"
$chkBossInf.Location = New-Object System.Drawing.Point(20, $by); $chkBossInf.Size = New-Object System.Drawing.Size(640, 26)
$page.Controls.Add($chkBossInf)
$by += 46

Add-Label "REGULAR ENEMIES" 15 $by 200 $bold | Out-Null
$by += 25
$chkJoin = New-Object System.Windows.Forms.CheckBox
$chkJoin.Text = "Join in, as set on the Enemies tab"
$chkJoin.Location = New-Object System.Drawing.Point(20, $by); $chkJoin.Size = New-Object System.Drawing.Size(400, 26)
$page.Controls.Add($chkJoin)
$by += 32
$lblJoin = Add-Label "" 20 $by 640
$lblJoin.Height = 48; $lblJoin.ForeColor = [System.Drawing.Color]::Gray

# ---------- below the tabs ----------
$page = $null
$y = 786
$btnApply = New-Object System.Windows.Forms.Button
$btnApply.Text = "Apply"; $btnApply.Font = $bold
$btnApply.Location = New-Object System.Drawing.Point(20, ($y + 5)); $btnApply.Size = New-Object System.Drawing.Size(100, 32)
$form.Controls.Add($btnApply); $form.AcceptButton = $btnApply
$btnReset = New-Object System.Windows.Forms.Button
$btnReset.Text = "Defaults"; $btnReset.Location = New-Object System.Drawing.Point(130, ($y + 5)); $btnReset.Size = New-Object System.Drawing.Size(90, 32)
$form.Controls.Add($btnReset)
$lblDirty = New-Object System.Windows.Forms.Label
$lblDirty.Location = New-Object System.Drawing.Point(230, ($y + 11)); $lblDirty.Size = New-Object System.Drawing.Size(220, 24)
$lblDirty.ForeColor = [System.Drawing.Color]::DarkOrange
$form.Controls.Add($lblDirty)
$y += 42
$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(20, $y); $lblStatus.Size = New-Object System.Drawing.Size(600, 60)
$lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$form.Controls.Add($lblStatus)

# ---------- logic ----------
$script:loading = $false
function Update-Pct($names, $barMap, $labelMap, $enabled) {
    $total = 0; foreach ($n in $names) { $total += $barMap[$n].Value }
    foreach ($n in $names) {
        if ($total -gt 0) { $labelMap[$n].Text = ("{0:0}%" -f (100.0 * $barMap[$n].Value / $total)) } else { $labelMap[$n].Text = "0%" }
        if ($barMap[$n].Value -eq 0 -or -not $enabled) { $labelMap[$n].ForeColor = [System.Drawing.Color]::Gray } else { $labelMap[$n].ForeColor = [System.Drawing.Color]::Black }
        $barMap[$n].Enabled = $enabled
    }
}
# exact mode: regular + Adv + mini-boss of one type
function Get-TypeSum($t) {
    $sum = [int]$nums[$t].Value
    if ($tierTypes -contains $t) { $sum += [int]$tierBoxes["AdvNum|$t"].Value + [int]$tierBoxes["MiniNum|$t"].Value }
    return $sum
}
function Get-ExactSum { $sum = 0; foreach ($t in $types) { $sum += (Get-TypeSum $t) }; return $sum }
function Get-BossSum { $sum = 0; foreach ($b in $bossList) { $sum += [int]$bossNums[$b].Value }; return $sum }
function Update-BossLabels {
    $sum = Get-BossSum
    if ($chkBoss.Checked) { $tabBosses.Text = "Bosses (ON)" } else { $tabBosses.Text = "Bosses" }
    if ($sum -eq 1) { $lblBossSum.Text = "1 boss" } else { $lblBossSum.Text = "$sum bosses, all fighting at once" }
    if ($chkBossInf.Checked -ne $chkInf.Checked) { $chkBossInf.Checked = $chkInf.Checked }
    if (-not $chkJoin.Checked) { $lblJoin.Text = "Off: only the bosses come." }
    else {
        if ($script:mixMode -eq "exact" -and $chkInf.Checked) { $at = Get-ExactSum } else { $at = [int]$numMax.Value }
        $lblJoin.Text = "Up to $at regular enemies fight next to the bosses. Bosses, Adv and mini-boss enemies share $maxTiers places (one per kind)."
    }
}
function Update-Labels {
    Update-BossLabels
    $exact = ($script:mixMode -eq "exact")
    $inf = $chkInf.Checked
    $sum = Get-ExactSum
    if ($exact) { $btnMode.Text = "Switch to percentages" } else { $btnMode.Text = "Switch to exact numbers" }
    foreach ($t in $types) { $bars[$t].Visible = -not $exact; $nums[$t].Visible = $exact }
    if ($exact) { $lblAdv.Text = "Adv"; $lblMini.Text = "Mini-boss" } else { $lblAdv.Text = "Adv %"; $lblMini.Text = "Mini-boss %" }
    foreach ($k in $tierTables) { foreach ($t in $tierTypes) { $tierBoxes["$k|$t"].Visible = (($k -like "*Num") -eq $exact) } }
    $lblReg.Visible = $exact
    foreach ($t in $tierTypes) {
        $left = 100 - [int]$tierBoxes["AdvPct|$t"].Value - [int]$tierBoxes["MiniPct|$t"].Value
        $regLabels[$t].Visible = (-not $exact) -and ($left -lt 100) -and ($bars[$t].Value -gt 0)
        if ($left -lt 0) { $regLabels[$t].Text = "over 100%" } else { $regLabels[$t].Text = "$left% regular" }
    }
    # exact numbers: the per-type numbers decide "fighting at once" (infinite) or the enemy count (fixed); show their sum there
    # never write the sum INTO the boxes (that overwrote the user's own values when Infinite was toggled, 2026-12-17):
    # the derived box is hidden and its label shows the sum in its place
    $countFromSum = $exact -and (-not $inf)
    $maxFromSum   = $exact -and $inf
    $numCount.Enabled = -not $inf
    $numCount.Visible = -not $countFromSum
    $numMax.Visible   = -not $maxFromSum
    if ($countFromSum) {
        $lblCountHint.Location = New-Object System.Drawing.Point(200, 41); $lblCountHint.Size = New-Object System.Drawing.Size(255, 24)
        $lblCountHint.Text = "$sum enemies (sum of the numbers below)"
    } else {
        $lblCountHint.Location = New-Object System.Drawing.Point(275, 41); $lblCountHint.Size = New-Object System.Drawing.Size(300, 24)
        $lblCountHint.Text = "enemies (then the arena ends)"
    }
    if ($maxFromSum) {
        $lblMaxHint.Location = New-Object System.Drawing.Point(177, 80); $lblMaxHint.Size = New-Object System.Drawing.Size(270, 24)
        $lblMaxHint.Text = "$sum enemies (sum of the numbers below)"
    } else {
        $lblMaxHint.Location = New-Object System.Drawing.Point(252, 80); $lblMaxHint.Size = New-Object System.Drawing.Size(200, 24)
        $lblMaxHint.Text = "enemies (at least 1)"
    }
    if ($exact) {
        if ($inf) { $what = "at once" } else { $what = "in total" }
        foreach ($t in $types) {
            $pctLabels[$t].Location = New-Object System.Drawing.Point(205, ($nums[$t].Location.Y + 2))
            $pctLabels[$t].Text = $what
            if ((Get-TypeSum $t) -eq 0) { $pctLabels[$t].ForeColor = [System.Drawing.Color]::Gray } else { $pctLabels[$t].ForeColor = [System.Drawing.Color]::Black }
        }
    } else {
        foreach ($t in $types) { $pctLabels[$t].Location = New-Object System.Drawing.Point(375, ($bars[$t].Location.Y + 6)) }
        Update-Pct $types $bars $pctLabels $true
    }
    Update-Pct $weaponList $wbars $wpctLabels $chkWeap.Checked
}
function Write-Settings {
    $b = { param($v) if ($v) { "true" } else { "false" } }
    $lines = @(
        "-- Custom Level settings. Written by the settings window (F6 in game, or tools\customlevel.bat in this folder); you can also edit it by hand.",
        "-- The mod re-reads this file every 2 s; changes are used at the next Custom Level start / restart.",
        "return {",
        "    Map       = `"$($mapList[[Math]::Max(0, $cmbMap.SelectedIndex)])`",  -- `"club`" or `"rain`"",
        "    Infinite  = $(& $b $chkInf.Checked),",
        "    Count     = $([int]$numCount.Value),",
        "    MaxAtOnce = $([int]$numMax.Value),",
        "    Weapons   = $(& $b $chkWeap.Checked),   -- each enemy only gets weapons it uses in the game",
        "    KeepBodies = $(& $b $chkKeep.Checked),  -- dead enemies stay in the level",
        "    MixMode   = `"$($script:mixMode)`",  -- `"percent`" = use Mix, `"exact`" = use Exact",
        "    -- boss mode: these bosses all fight at once. BossStyle `"full`" = 2 phases, `"single`" = one. BossJoin = the regular enemies come too.",
        "    BossMode  = $(& $b $chkBoss.Checked),",
        "    BossStyle = `"$(if ($radSingle.Checked) { "single" } else { "full" })`",",
        "    BossJoin  = $(& $b $chkJoin.Checked),",
        "    Bosses = {   -- Fengjie = Jinfeng")
    foreach ($bn in $bossList) { $lines += ("        {0,-12} = {1}," -f $bn, [int]$bossNums[$bn].Value) }
    $lines += @("    },",
        "    -- share of each enemy type (turned into percentages). 0 = type off.",
        "    Mix = {")
    foreach ($t in $types) { $lines += ("        {0,-12} = {1}," -f $t, $bars[$t].Value) }
    $lines += @("    },", "    -- exact number of REGULAR enemies of each type (stronger ones: AdvNum / MiniNum). With Infinite = how many fight at once, else = in total.", "    Exact = {")
    foreach ($t in $types) { $lines += ("        {0,-12} = {1}," -f $t, [int]$nums[$t].Value) }
    $lines += "    },"
    $lines += "    -- stronger variants. Pct = % of that type (percent mode; the rest are regular), Num = their own number (exact mode)."
    foreach ($k in $tierTables) {
        $lines += "    $k = {"
        foreach ($t in $tierTypes) { $lines += ("        {0,-12} = {1}," -f $t, [int]$tierBoxes["$k|$t"].Value) }
        $lines += "    },"
    }
    $lines += @("    -- share of each weapon (turned into percentages). 0 = weapon off.", "    WeaponMix = {")
    foreach ($w in $weaponList) { $lines += ("        {0,-12} = {1}," -f $w, $wbars[$w].Value) }
    $lines += @("    },", "}")
    try {
        [System.IO.File]::WriteAllText($settings, (($lines -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
        return $true
    } catch { $lblStatus.Text = "Could not save: $($_.Exception.Message)"; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return $false }
}
function Set-Ui($s) {
    $script:loading = $true
    $cmbMap.SelectedIndex = [Math]::Max(0, [array]::IndexOf($mapList, $s.Map))
    $chkInf.Checked = $s.Infinite; $numCount.Value = [Math]::Max(1, [Math]::Min(999, $s.Count))
    $numMax.Value = [Math]::Max(1, [Math]::Min(999, $s.MaxAtOnce)); $chkWeap.Checked = $s.Weapons; $chkKeep.Checked = $s.KeepBodies
    $script:mixMode = $s.MixMode
    foreach ($t in $types)      { $bars[$t].Value  = [Math]::Max(0, [Math]::Min(100, $s.Mix[$t])); $nums[$t].Value = [Math]::Max(0, [Math]::Min(999, $s.Exact[$t])) }
    foreach ($k in $tierTables) { foreach ($t in $tierTypes) { $b = $tierBoxes["$k|$t"]; $b.Value = [Math]::Max(0, [Math]::Min($b.Maximum, $s[$k][$t])) } }
    foreach ($w in $weaponList) { $wbars[$w].Value = [Math]::Max(0, [Math]::Min(100, $s.WeaponMix[$w])) }
    $chkBoss.Checked = $s.BossMode; $chkJoin.Checked = $s.BossJoin; $chkBossInf.Checked = $s.Infinite
    $radSingle.Checked = ($s.BossStyle -eq "single"); $radFull.Checked = -not $radSingle.Checked
    foreach ($b in $bossList) { $bossNums[$b].Value = [Math]::Max(0, [Math]::Min($maxBosses, $s.Bosses[$b])) }
    $script:loading = $false
    Update-Labels
}

# changes are only saved with Apply
$changed = { Update-Labels; if (-not $script:loading) { $lblDirty.Text = "unsaved changes - press Apply" } }
$cmbMap.Add_SelectedIndexChanged($changed)
$chkInf.Add_CheckedChanged($changed); $chkWeap.Add_CheckedChanged($changed); $chkKeep.Add_CheckedChanged($changed)
$numCount.Add_ValueChanged($changed); $numMax.Add_ValueChanged($changed)
foreach ($t in $types)      { $bars[$t].Add_ValueChanged($changed); $nums[$t].Add_ValueChanged($changed) }
foreach ($w in $weaponList) { $wbars[$w].Add_ValueChanged($changed) }
foreach ($b in $tierBoxes.Values) { $b.Add_ValueChanged($changed) }
$chkBoss.Add_CheckedChanged($changed); $chkJoin.Add_CheckedChanged($changed); $radFull.Add_CheckedChanged($changed)
$chkBossInf.Add_CheckedChanged({ if ($chkInf.Checked -ne $chkBossInf.Checked) { $chkInf.Checked = $chkBossInf.Checked } })   # -> $changed
# choosing a boss switches boss mode on
foreach ($b in $bossList) { $bossNums[$b].Add_ValueChanged({ if (-not $script:loading -and $this.Value -gt 0) { $chkBoss.Checked = $true }; & $changed }) }
# A number box emptied by the user stays blank on screen but keeps its OLD value (WinForms quirk), so the window showed
# something other than what got saved (2026-12-17). Empty enemy-number box = 0; empty count / at-once box = its last value.
function Fix-BlankBoxes {
    foreach ($t in $types) {
        if ($nums[$t].Text.Trim() -eq "") { $nums[$t].Value = 0; $nums[$t].Text = "0" }
    }
    foreach ($b in $tierBoxes.Values) { if ($b.Text.Trim() -eq "") { $b.Value = 0; $b.Text = "0" } }
    foreach ($b in $bossList) { if ($bossNums[$b].Text.Trim() -eq "") { $bossNums[$b].Value = 0; $bossNums[$b].Text = "0" } }
    foreach ($n in @($numCount, $numMax)) {
        if ($n.Text.Trim() -eq "") { $n.Text = [string]$n.Value }
    }
}
foreach ($n in @($numCount, $numMax) + @($types | ForEach-Object { $nums[$_] }) + @($tierBoxes.Values) + @($bossNums.Values)) { $n.Add_Leave({ Fix-BlankBoxes }) }
# what's wrong with the stronger-variant boxes ("" = fine)
function Get-TierError {
    $exact = ($script:mixMode -eq "exact"); $used = 0
    if ($exact) { $suffix = "Num" } else { $suffix = "Pct" }
    foreach ($t in $tierTypes) {
        $adv = [int]$tierBoxes["Adv$suffix|$t"].Value; $mini = [int]$tierBoxes["Mini$suffix|$t"].Value
        if (-not $exact -and ($adv + $mini) -gt 100) { return "${t}: Adv % + mini-boss % can't be more than 100." }
        if ($exact -or $bars[$t].Value -gt 0) { if ($adv -gt 0) { $used++ }; if ($mini -gt 0) { $used++ } }
    }
    if ($chkBoss.Checked) {
        $kinds = 0; foreach ($b in $bossList) { if ($bossNums[$b].Value -gt 0) { $kinds++ } }
        if (($used + $kinds) -gt $maxTiers) { return "Only $maxTiers special kinds fit at once: you chose $kinds bosses + $used Adv / mini-boss kinds. Remove some, or untick 'Join in'." }
    }
    if ($used -gt $maxTiers) { return "The game has room for $maxTiers stronger kinds at once (you chose $used). Set some Adv or mini-boss boxes to 0." }
    return ""
}
$btnMode.Add_Click({
    if ($script:mixMode -eq "exact") { $script:mixMode = "percent" } else { $script:mixMode = "exact" }
    & $changed
})
$btnApply.Add_Click({
    Fix-BlankBoxes
    $useEnemies = (-not $chkBoss.Checked) -or $chkJoin.Checked
    if ($chkBoss.Checked) {
        $sum = Get-BossSum
        if ($sum -eq 0) { $lblStatus.Text = "Boss mode is on: choose at least one boss."; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return }
        if ($sum -gt $maxBosses) { $lblStatus.Text = "The arena has $maxBosses spawn points: choose at most $maxBosses bosses (now $sum)."; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return }
    }
    $total = 0
    if ($script:mixMode -eq "exact") { $total = Get-ExactSum } else { foreach ($t in $types) { $total += $bars[$t].Value } }
    if ($useEnemies -and $total -eq 0) { $lblStatus.Text = "Set at least one enemy type above 0."; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return }
    $tierErr = if ($useEnemies) { Get-TierError } else { "" }
    if ($tierErr) { $lblStatus.Text = $tierErr; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return }
    if (Write-Settings) {
        $lblDirty.Text = ""
        $lblStatus.Text = "Saved - waiting for the mod (needs the game running)..."; $lblStatus.ForeColor = [System.Drawing.Color]::DarkOrange
    }
})
$btnReset.Add_Click({ Set-Ui $defaults; $lblDirty.Text = "unsaved changes - press Apply" })

# show the mod's answer
$statusTimer = New-Object System.Windows.Forms.Timer; $statusTimer.Interval = 1000
$statusTimer.Add_Tick({
    if ($lblStatus.ForeColor -eq [System.Drawing.Color]::Red -and $lblStatus.Text -notmatch '^Mod:') { return }   # keep local errors visible
    if (Test-Path $statusFile) {
        $line = (Get-Content $statusFile -Raw).Trim()
        $lblStatus.Text = "Mod: $line"
        if ($line -match 'APPLIED') { $lblStatus.ForeColor = [System.Drawing.Color]::Green }
        elseif ($line -match 'ERROR') { $lblStatus.ForeColor = [System.Drawing.Color]::Red }
        else { $lblStatus.ForeColor = [System.Drawing.Color]::DarkOrange }
    } else {
        $lblStatus.Text = "Mod: no answer yet (start Sifu)"; $lblStatus.ForeColor = [System.Drawing.Color]::Gray
    }
})
$statusTimer.Start()

Set-Ui (Read-Settings)
[void]$form.ShowDialog()
