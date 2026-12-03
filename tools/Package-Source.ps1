[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$dashRoot = Split-Path -Parent $PSScriptRoot
$dashOutput = Join-Path $dashRoot 'build/oasis-source.zip'
New-Item -ItemType Directory -Force (Split-Path -Parent $dashOutput) | Out-Null
$dashFiles = Get-ChildItem -LiteralPath $dashRoot -File -Recurse -Force | Where-Object {
    $dashRelative = [IO.Path]::GetRelativePath($dashRoot, $_.FullName).Replace('\','/')
    $dashRelative -notmatch '^(\.godot|\.git|\.github|build|test-output|\.codex-attachments)/' -and
    $dashRelative -notmatch '\.(keystore|jks|dpapi|pem|tmp)$' -and $dashRelative -notmatch 'signing.*\.json$'
}
$dashStream = [IO.File]::Create($dashOutput)
$dashZip = [IO.Compression.ZipArchive]::new($dashStream, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($dashFile in $dashFiles) {
        $dashRelative = [IO.Path]::GetRelativePath($dashRoot, $dashFile.FullName).Replace('\','/')
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($dashZip, $dashFile.FullName, $dashRelative, [IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally { $dashZip.Dispose(); $dashStream.Dispose() }
Get-Item -LiteralPath $dashOutput | Select-Object Name,Length
