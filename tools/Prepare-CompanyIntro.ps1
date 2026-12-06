[CmdletBinding()]
param(
    [string]$Source = (Join-Path $PSScriptRoot 'source-media/company-intro.mp4'),
    [string]$Ffmpeg = 'ffmpeg'
)
$ErrorActionPreference = 'Stop'
$dashRoot = Split-Path -Parent $PSScriptRoot
$dashBranding = Join-Path $dashRoot 'assets/branding'
New-Item -ItemType Directory -Force $dashBranding | Out-Null
& $Ffmpeg -hide_banner -loglevel error -i $Source -vf 'scale=540:960:flags=lanczos,fps=30' -c:v libtheora -q:v 8 -g 30 -pix_fmt yuv420p -an -t 3 -y (Join-Path $dashBranding 'company-intro.ogv')
if ($LASTEXITCODE -ne 0) { throw 'Company intro video conversion failed.' }
& $Ffmpeg -hide_banner -loglevel error -ss 1.8 -i $Source -vf 'scale=540:960:flags=lanczos' -frames:v 1 -update 1 -y (Join-Path $dashBranding 'company-poster.png')
if ($LASTEXITCODE -ne 0) { throw 'Company intro fallback frame extraction failed.' }
Get-ChildItem -LiteralPath $dashBranding -File | Select-Object Name,Length
