param([string]$Report = "updated")
$ErrorActionPreference = 'Stop'
$Project = Split-Path -Parent $PSScriptRoot
$Godot = Join-Path (Split-Path -Parent $Project) 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
if (!(Test-Path -LiteralPath $Godot)) { throw "Godot not found: $Godot" }
$Reports = Join-Path $PSScriptRoot 'reports'
New-Item -ItemType Directory -Force $Reports | Out-Null
& $Godot --headless --path $Project --script res://tests/balance_simulation.gd --log-file (Join-Path $Reports "$Report.log") -- (Join-Path $Reports "$Report.json")
if ($LASTEXITCODE -ne 0) { throw "Simulation exited with $LASTEXITCODE" }
if (Get-Command node -ErrorAction SilentlyContinue) { & node (Join-Path $PSScriptRoot 'summarize_balance.cjs') $Reports }