[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$Revision,
    [Parameter(Mandatory)][ValidatePattern('^v[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$')][string]$Tag,
    [string]$Pack = 'build/oasis-game.pck',
    [string]$Output = 'build/oasis-update.json'
)
$ErrorActionPreference = 'Stop'
$dashPack = Get-Item -LiteralPath $Pack
if ($dashPack.Length -le 0 -or $dashPack.Length -gt 64MB) { throw 'Content must be between 1 byte and 64 MiB.' }
$dashKeyPath = Join-Path $env:LOCALAPPDATA 'CodexAndroidBuild/signing/oasis-content.dpapi'
$dashSecret = (Get-Content -LiteralPath $dashKeyPath -Raw).Trim() | ConvertTo-SecureString
$dashPayload = [ordered]@{
    protocol=1; app='games.dunedash.runner'; engine='4.7'; min_bootstrap=1
    revision=$Revision; tag=$Tag; pack_bytes=$dashPack.Length
    sha256=(Get-FileHash -LiteralPath $dashPack.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
} | ConvertTo-Json -Compress
$dashBytes = [Text.Encoding]::UTF8.GetBytes($dashPayload)
$dashRsa = [Security.Cryptography.RSA]::Create()
try {
    $dashRsa.FromXmlString([Net.NetworkCredential]::new('', $dashSecret).Password)
    $dashSignature = $dashRsa.SignData($dashBytes, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
} finally { $dashRsa.Dispose() }
$dashEnvelope = [ordered]@{payload=[Convert]::ToBase64String($dashBytes); signature=[Convert]::ToBase64String($dashSignature)} | ConvertTo-Json -Compress
[IO.File]::WriteAllText($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output), $dashEnvelope)
Write-Output "Signed revision $Revision ($Tag)."
