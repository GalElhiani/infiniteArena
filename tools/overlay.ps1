# InfiniteArena debug overlay
# A small, transparent, click-through, always-on-top text over the Sifu window.
# Reads the mod's heartbeat file (status.txt, written every second by the mod).
#   green  = mod running and updating
#   grey   = no heartbeat for 3+ seconds (mod stopped, game closed or crashed)
# Only visible over the game in BORDERLESS or WINDOWED mode (not exclusive fullscreen).
# Start: overlay.bat. Stop: overlay_stop.bat (it has no window to close; it's click-through).

param(
    [string]$StatusFile = "C:\Program Files\Epic Games\Sifu\Sifu\Binaries\Win64\ue4ss\Mods\InfiniteArena\status.txt",
    [int]$OffsetX = 20,          # pixels from the game window's left edge
    [double]$OffsetYRatio = 0.4  # fraction of the game window's height
)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class OvlWin {
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
}
"@

$form = New-Object System.Windows.Forms.Form
$form.FormBorderStyle = 'None'
$form.ShowInTaskbar = $false
$form.TopMost = $true
$form.StartPosition = 'Manual'
$form.BackColor = [System.Drawing.Color]::Magenta
$form.TransparencyKey = [System.Drawing.Color]::Magenta
$form.AutoSize = $true
$form.AutoSizeMode = 'GrowAndShrink'

$label = New-Object System.Windows.Forms.Label
$label.AutoSize = $true
$label.Font = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
$label.ForeColor = [System.Drawing.Color]::Gray
$label.BackColor = [System.Drawing.Color]::Magenta
$label.Text = "InfiniteArena: waiting for mod..."
$form.Controls.Add($label)

# Click-through: WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW
$form.Add_Shown({
    $GWL_EXSTYLE = -20
    $ex = [OvlWin]::GetWindowLong($form.Handle, $GWL_EXSTYLE)
    [void][OvlWin]::SetWindowLong($form.Handle, $GWL_EXSTYLE, ($ex -bor 0x80000 -bor 0x20 -bor 0x80))
})

$green = [System.Drawing.Color]::FromArgb(40, 255, 40)
$grey  = [System.Drawing.Color]::Gray

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
$timer.Add_Tick({
    # Follow the game window (fall back to the screen's left edge).
    $x = $OffsetX; $y = [int]([System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height * $OffsetYRatio)
    $p = Get-Process Sifu-Win64-Shipping -ErrorAction SilentlyContinue |
         Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -notlike "UE4SS*" } | Select-Object -First 1
    if ($p) {
        $r = New-Object OvlWin+RECT
        if ([OvlWin]::GetWindowRect($p.MainWindowHandle, [ref]$r)) {
            $x = $r.L + $OffsetX
            $y = $r.T + [int](($r.B - $r.T) * $OffsetYRatio)
        }
    }
    $form.Location = New-Object System.Drawing.Point($x, $y)

    # Read the heartbeat.
    $status = @{}
    $fresh = $false
    if (Test-Path -LiteralPath $StatusFile) {
        try {
            foreach ($line in [System.IO.File]::ReadAllLines($StatusFile)) {
                $kv = $line.Split('=', 2)
                if ($kv.Count -eq 2) { $status[$kv[0]] = $kv[1] }
            }
            $age = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - [long]$status['time']
            $fresh = $age -le 3
        } catch { }
    }

    if ($fresh -and $status['enabled'] -eq 'true') {
        $label.ForeColor = $green
        $text = "InfiniteArena Active"
        if ($status['runTime']) {
            # Scoring (Phase 3d): Custom Level run numbers. Live while the player is alive, frozen afterwards.
            $sec = [int]$status['runTime']
            $clock = "{0}:{1:D2}" -f [math]::Floor($sec / 60), ($sec % 60)
            $nums = "Time $clock   Kills $($status['runKills'])   Style $($status['runStyle'])"
            if ($status['runLive'] -eq 'true') { $text += "`n$nums" } else { $text += "`nLast run:  $nums" }
        } elseif ($status['inArena'] -eq 'true') {
            $text += "`nkills: $($status['kills'])   endless round: $($status['endlessRound'])"
        } elseif ($status['preApplied'] -and $status['preApplied'] -ne 'no') {
            $text += "`nready: $($status['arena']) ($($status['preApplied']) endless)"
        }
        $label.Text = $text
    } elseif ($fresh) {
        $label.ForeColor = $grey
        $label.Text = "InfiniteArena loaded (disabled in config)"
    } else {
        $label.ForeColor = $grey
        $label.Text = "InfiniteArena: not running"
    }
})
$timer.Start()

[System.Windows.Forms.Application]::Run($form)
