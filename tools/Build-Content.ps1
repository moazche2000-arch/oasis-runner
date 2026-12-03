[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$Revision,
    [Parameter(Mandatory)][ValidatePattern('^v[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$')][string]$Tag,
    [string]$Godot = 'Godot_v4.7.2-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$dashRoot = Split-Path -Parent $PSScriptRoot
Push-Location $dashRoot
try {
    New-Item -ItemType Directory -Force build | Out-Null
    & $Godot --headless --path . --export-pack 'Android Content' build/oasis-game.pck
    if ($LASTEXITCODE -ne 0) { throw 'Content export failed.' }
    & "$PSScriptRoot/Sign-ContentPack.ps1" -Revision $Revision -Tag $Tag
    if ($Revision -lt 2147483647) {
        & "$PSScriptRoot/Sign-ContentPack.ps1" -Revision ($Revision + 1) -Tag v999.0.0 -Output build/oasis-test-next.json
    }
    & $Godot --headless --path . --script res://tests/update_test.gd
    if ($LASTEXITCODE -ne 0) { throw 'Signed content verification failed.' }
    Write-Output "Upload oasis-game.pck and oasis-update.json together to release $Tag. Publish the release only when both uploads finish."
} finally { Pop-Location }
