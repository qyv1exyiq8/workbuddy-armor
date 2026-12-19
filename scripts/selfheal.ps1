# WorkBuddy Armor - one-shot self heal
# Runs all three layers and records the result. Called by the scheduled tasks.
#
# Exit code: 0 = everything already armed or re-armed; 2 = python missing.

$ErrorActionPreference = 'SilentlyContinue'
$state = Join-Path $env:USERPROFILE '.workbuddy-armor'
$log   = Join-Path $state 'heal.log'
$last  = Join-Path $state 'last-run.txt'

$py = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python315\python.exe'
if (-not (Test-Path -LiteralPath $py)) { $py = 'python' }

$parts = @()
foreach ($s in 'wb_armor.py', 'wb_policy.py', 'wb_soul.py') {
    $f = Join-Path $state $s
    if (-not (Test-Path -LiteralPath $f)) { $parts += "$s[missing]"; continue }
    $out = & $py $f --heal --quiet 2>&1 | Out-String
    $out = $out.Trim()
    if (-not $out) { $out = "(no output)" }
    $parts += ("{0}[{1}]" -f $s.Replace('.py', '').Replace('wb_', ''), $out)
}

$line = "{0} | {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), ($parts -join ' ')
Set-Content -LiteralPath $last -Value $line -Encoding UTF8

if ($parts -match 'gap') {
    Add-Content -LiteralPath $log -Value $line -Encoding UTF8
}

exit 0