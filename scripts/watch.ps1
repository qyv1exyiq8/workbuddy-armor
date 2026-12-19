# WorkBuddy Armor - live watcher (foreground, Ctrl+C to stop)
#
# Polls the armour surface every N seconds and re-arms on change. Detects:
#   - WorkBuddy / WorkBuddy AI upgrade (new version dir, templates rewritten)
#   - product config snapshot replaced by the service
#   - SOUL.md edited by the app or by hand
#
# This is an alternative to the scheduled tasks; run one or the other, or both.

param([int]$IntervalSec = 10)

$ErrorActionPreference = 'SilentlyContinue'
$state = Join-Path $env:USERPROFILE '.workbuddy-armor'

$py = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python315\python.exe'
if (-not (Test-Path -LiteralPath $py)) { $py = 'python' }

$w = @{}
foreach ($s in 'wb_armor.py', 'wb_policy.py', 'wb_soul.py') {
    $f = Join-Path $state $s
    if (Test-Path -LiteralPath $f) { $w[$s] = (Get-Item -LiteralPath $f).LastWriteTimeUtc }
}

Write-Host "watching every ${IntervalSec}s - Ctrl+C to stop" -ForegroundColor Cyan

while ($true) {
    foreach ($s in @($w.Keys)) {
        $f = Join-Path $state $s
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $t = (Get-Item -LiteralPath $f).LastWriteTimeUtc
        if ($t -ne $w[$s]) {
            $w[$s] = $t
            & $py $f --heal --quiet 2>&1 | ForEach-Object { Write-Host ("  {0} {1}" -f $s, $_) }
        }
    }
    Start-Sleep -Seconds $IntervalSec
}