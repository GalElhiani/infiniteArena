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
$types      = @("Servant", "Grunt", "Flashkick", "BigGuy", "Bodyguard", "Firedisciple", "SuperGrunt")   # SuperGrunt = spawns as the buffed "Last Man" Grunt (2026-12-04)
$weaponList = @("Bottle", "WoodenStick", "WoodBat", "BoStaff", "MetalBat", "Knife", "Machete")
$weaponText = @{ Bottle = "Bottle"; WoodenStick = "Wooden stick"; WoodBat = "Wooden bat"; BoStaff = "Bo staff"; MetalBat = "Metal bat"; Knife = "Knife (kodachi)"; Machete = "Machete" }
$defaults   = @{ Infinite = $true; Count = 50; MaxAtOnce = 8; Weapons = $true; KeepBodies = $false;
                 Mix = @{ Servant = 40; Grunt = 25; Flashkick = 15; BigGuy = 10; Bodyguard = 10; Firedisciple = 0; SuperGrunt = 0 };
                 WeaponMix = @{ Bottle = 15; WoodenStick = 15; WoodBat = 15; BoStaff = 15; MetalBat = 15; Knife = 15; Machete = 10 } }

# ---------- read current settings (simple patterns; the file is written by this window) ----------
function Read-Settings {
    $s = @{ Infinite = $defaults.Infinite; Count = $defaults.Count; MaxAtOnce = $defaults.MaxAtOnce; Weapons = $defaults.Weapons; KeepBodies = $defaults.KeepBodies; Mix = @{}; WeaponMix = @{} }
    foreach ($t in $types) { $s.Mix[$t] = $defaults.Mix[$t] }
    foreach ($w in $weaponList) { $s.WeaponMix[$w] = $defaults.WeaponMix[$w] }
    if (Test-Path $settings) {
        $txt = Get-Content $settings -Raw
        if ($txt -match '(?m)^\s*Infinite\s*=\s*(true|false)')  { $s.Infinite  = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^\s*Count\s*=\s*(\d+)')            { $s.Count     = [int]$Matches[1] }
        if ($txt -match '(?m)^\s*MaxAtOnce\s*=\s*(\d+)')        { $s.MaxAtOnce = [int]$Matches[1] }
        if ($txt -match '(?m)^\s*Weapons\s*=\s*(true|false)')   { $s.Weapons   = ($Matches[1] -eq 'true') }
        if ($txt -match '(?m)^\s*KeepBodies\s*=\s*(true|false)') { $s.KeepBodies = ($Matches[1] -eq 'true') }
        foreach ($t in $types)      { if ($txt -match "(?m)^\s*$t\s*=\s*(\d+)") { $s.Mix[$t] = [int]$Matches[1] } }
        foreach ($w in $weaponList) { if ($txt -match "(?m)^\s*$w\s*=\s*(\d+)") { $s.WeaponMix[$w] = [int]$Matches[1] } }
    }
    return $s
}

# ---------- UI ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Sifu - Custom Level settings"
$form.Size = New-Object System.Drawing.Size(470, 920)
$form.FormBorderStyle = "FixedDialog"; $form.MaximizeBox = $false
$form.StartPosition = "CenterScreen"
$form.TopMost = $true            # stay above the game (borderless / windowed mode)
$font = New-Object System.Drawing.Font("Segoe UI", 10)
$bold = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Font = $font

function Add-Label($text, $x, $y, $w = 200, $f = $font) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point($x, $y); $l.Size = New-Object System.Drawing.Size($w, 24); $l.Font = $f
    $form.Controls.Add($l); return $l
}
# one slider row with a live % label; returns @(trackbar, label)
function Add-Bar($text, $y) {
    Add-Label $text 20 ($y + 6) 100 | Out-Null
    $tb = New-Object System.Windows.Forms.TrackBar
    $tb.Minimum = 0; $tb.Maximum = 100; $tb.TickFrequency = 10; $tb.SmallChange = 5; $tb.LargeChange = 10
    $tb.Location = New-Object System.Drawing.Point(120, $y); $tb.Size = New-Object System.Drawing.Size(250, 45)
    $form.Controls.Add($tb)
    return @($tb, (Add-Label "" 375 ($y + 6) 70))
}

Add-Label "ENEMY COUNT" 15 12 200 $bold | Out-Null
$chkInf = New-Object System.Windows.Forms.CheckBox
$chkInf.Text = "Infinite"; $chkInf.Location = New-Object System.Drawing.Point(20, 38); $chkInf.Size = New-Object System.Drawing.Size(90, 26)
$form.Controls.Add($chkInf)
Add-Label "or exactly" 120 41 75 | Out-Null
$numCount = New-Object System.Windows.Forms.NumericUpDown
$numCount.Minimum = 1; $numCount.Maximum = 999; $numCount.Location = New-Object System.Drawing.Point(198, 38); $numCount.Size = New-Object System.Drawing.Size(70, 26)
$form.Controls.Add($numCount)
Add-Label "enemies (then the arena ends)" 275 41 180 | Out-Null

Add-Label "FIGHTING AT ONCE" 15 80 160 $bold | Out-Null
$numMax = New-Object System.Windows.Forms.NumericUpDown
$numMax.Minimum = 1; $numMax.Maximum = 99; $numMax.Location = New-Object System.Drawing.Point(175, 78); $numMax.Size = New-Object System.Drawing.Size(70, 26)
$form.Controls.Add($numMax)
Add-Label "enemies (at least 1)" 252 80 180 | Out-Null

Add-Label "ENEMY MIX" 15 120 200 $bold | Out-Null
$bars = @{}; $pctLabels = @{}
$y = 145
foreach ($t in $types) { $r = Add-Bar $t $y; $bars[$t] = $r[0]; $pctLabels[$t] = $r[1]; $y += 38 }

$y += 8
Add-Label "WEAPONS" 15 $y 90 $bold | Out-Null
$chkWeap = New-Object System.Windows.Forms.CheckBox
$chkWeap.Text = "On (only Servants and Grunts carry weapons)"
$chkWeap.Location = New-Object System.Drawing.Point(110, ($y - 2)); $chkWeap.Size = New-Object System.Drawing.Size(340, 26)
$form.Controls.Add($chkWeap)
$y += 27
$wbars = @{}; $wpctLabels = @{}
foreach ($w in $weaponList) { $r = Add-Bar $weaponText[$w] $y; $wbars[$w] = $r[0]; $wpctLabels[$w] = $r[1]; $y += 38 }

Add-Label "OTHER" 15 ($y + 4) 70 $bold | Out-Null
$chkKeep = New-Object System.Windows.Forms.CheckBox
$chkKeep.Text = "Keep dead enemies (bodies stay in the level)"
$chkKeep.Location = New-Object System.Drawing.Point(110, ($y + 2)); $chkKeep.Size = New-Object System.Drawing.Size(340, 26)
$form.Controls.Add($chkKeep)
$y += 34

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
$lblStatus.Location = New-Object System.Drawing.Point(20, $y); $lblStatus.Size = New-Object System.Drawing.Size(430, 60)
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
function Update-Labels {
    $numCount.Enabled = -not $chkInf.Checked
    Update-Pct $types $bars $pctLabels $true
    Update-Pct $weaponList $wbars $wpctLabels $chkWeap.Checked
}
function Write-Settings {
    $b = { param($v) if ($v) { "true" } else { "false" } }
    $lines = @(
        "-- Custom Level settings. Written by the settings window (F6 in game, or tools\customlevel.bat in this folder); you can also edit it by hand.",
        "-- The mod re-reads this file every 2 s; changes are used at the next Custom Level start / restart.",
        "return {",
        "    Infinite  = $(& $b $chkInf.Checked),",
        "    Count     = $([int]$numCount.Value),",
        "    MaxAtOnce = $([int]$numMax.Value),",
        "    Weapons   = $(& $b $chkWeap.Checked),   -- only Servants and Grunts carry weapons",
        "    KeepBodies = $(& $b $chkKeep.Checked),  -- dead enemies stay in the level",
        "    -- share of each enemy type (turned into percentages). 0 = type off.",
        "    Mix = {")
    foreach ($t in $types) { $lines += ("        {0,-12} = {1}," -f $t, $bars[$t].Value) }
    $lines += @("    },", "    -- share of each weapon (turned into percentages). 0 = weapon off.", "    WeaponMix = {")
    foreach ($w in $weaponList) { $lines += ("        {0,-12} = {1}," -f $w, $wbars[$w].Value) }
    $lines += @("    },", "}")
    try {
        [System.IO.File]::WriteAllText($settings, (($lines -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
        return $true
    } catch { $lblStatus.Text = "Could not save: $($_.Exception.Message)"; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return $false }
}
function Set-Ui($s) {
    $script:loading = $true
    $chkInf.Checked = $s.Infinite; $numCount.Value = [Math]::Max(1, [Math]::Min(999, $s.Count))
    $numMax.Value = [Math]::Max(1, [Math]::Min(99, $s.MaxAtOnce)); $chkWeap.Checked = $s.Weapons; $chkKeep.Checked = $s.KeepBodies
    foreach ($t in $types)      { $bars[$t].Value  = [Math]::Max(0, [Math]::Min(100, $s.Mix[$t])) }
    foreach ($w in $weaponList) { $wbars[$w].Value = [Math]::Max(0, [Math]::Min(100, $s.WeaponMix[$w])) }
    $script:loading = $false
    Update-Labels
}

# changes are only saved with Apply
$changed = { Update-Labels; if (-not $script:loading) { $lblDirty.Text = "unsaved changes - press Apply" } }
$chkInf.Add_CheckedChanged($changed); $chkWeap.Add_CheckedChanged($changed); $chkKeep.Add_CheckedChanged($changed)
$numCount.Add_ValueChanged($changed); $numMax.Add_ValueChanged($changed)
foreach ($t in $types)      { $bars[$t].Add_ValueChanged($changed) }
foreach ($w in $weaponList) { $wbars[$w].Add_ValueChanged($changed) }
$btnApply.Add_Click({
    $total = 0; foreach ($t in $types) { $total += $bars[$t].Value }
    if ($total -eq 0) { $lblStatus.Text = "Set at least one enemy type above 0."; $lblStatus.ForeColor = [System.Drawing.Color]::Red; return }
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
