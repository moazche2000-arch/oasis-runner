[CmdletBinding()]
param([switch]$Initialize)
$ErrorActionPreference = 'Stop'
$dashRoot = Split-Path -Parent $PSScriptRoot
$dashKeyDir = Join-Path $env:LOCALAPPDATA 'CodexAndroidBuild/signing'
$dashKeyPath = Join-Path $dashKeyDir 'oasis-content.dpapi'
$dashPublicPath = Join-Path $dashRoot 'startup/trusted_key.gd'
if (Test-Path -LiteralPath $dashKeyPath) {
    Write-Output 'Existing content signing key retained.'
    return
}
if (!$Initialize -or (Test-Path -LiteralPath $dashPublicPath)) {
    throw 'Restore the existing signing key. For a NEW project only, use -Initialize before generating its first APK.'
}
New-Item -ItemType Directory -Force -Path $dashKeyDir | Out-Null
$dashRsa = [Security.Cryptography.RSA]::Create(3072)
try {
    $dashPrivate = ConvertTo-SecureString -String $dashRsa.ToXmlString($true) -AsPlainText -Force
    $dashPrivate | ConvertFrom-SecureString | Set-Content -LiteralPath $dashKeyPath
    $dashPublic = $dashRsa.ExportSubjectPublicKeyInfoPem()
    [IO.File]::WriteAllText($dashPublicPath, ('extends RefCounted' + "`n`n" + 'const PUBLIC_KEY := """' + $dashPublic + "`n" + '"""' + "`n"))
} finally { $dashRsa.Dispose() }
Write-Output 'Content signing key stored outside the project; only the public key is included in the game.'
