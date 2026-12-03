param(
    [switch]$Qa,
    [switch]$Offline,
    [string]$Godot = 'Godot_v4.7.2-stable_win64_console.exe',
    [string]$JavaSdk = $env:JAVA_HOME,
    [string]$AndroidSdk = $env:ANDROID_HOME
)
$ErrorActionPreference = 'Stop'
if ($Qa -and $Offline) { throw 'Choose either -Qa or -Offline.' }
$dashProject = Split-Path -Parent $PSScriptRoot
$dashVersion = [regex]::Match((Get-Content (Join-Path $dashProject 'project.godot') -Raw), '(?m)^config/version="([^"]+)"').Groups[1].Value
if (!$dashVersion) { throw 'Project version is missing.' }
$dashOutput = Join-Path $dashProject 'build\OasisRunner-Android.apk'
if ($Qa) { $dashOutput = Join-Path $dashProject 'build\OasisRunner-QA.apk' }
if ($Offline) { $dashOutput = Join-Path $dashProject 'build\OasisRunner-Offline.apk' }
$dashSettingsPath = Join-Path $env:APPDATA 'Godot\editor_settings-4.7.tres'
if (!$JavaSdk -or !$AndroidSdk) {
    $dashConfigured = Get-Content -LiteralPath $dashSettingsPath -Raw
    if (!$JavaSdk) { $JavaSdk = [regex]::Match($dashConfigured, '(?m)^export/android/java_sdk_path = "([^"]+)"').Groups[1].Value }
    if (!$AndroidSdk) { $AndroidSdk = [regex]::Match($dashConfigured, '(?m)^export/android/android_sdk_path = "([^"]+)"').Groups[1].Value }
}
$dashSigningDir = Join-Path $env:LOCALAPPDATA 'CodexAndroidBuild\keystores'
$dashSigningFile = Join-Path $dashSigningDir 'dune-dash-signing.json'
$dashKeystore = Join-Path $dashSigningDir 'dune-dash-release.keystore'
if (!(Test-Path -LiteralPath (Join-Path $JavaSdk 'bin\java.exe'))) { throw 'Java SDK path is invalid.' }
if (!(Test-Path -LiteralPath (Join-Path $AndroidSdk 'build-tools\35.0.1\apksigner.bat'))) { throw 'Android build-tools 35.0.1 are required.' }
New-Item -ItemType Directory -Force -Path $dashSigningDir,(Join-Path $dashProject 'build') | Out-Null
if (!(Test-Path -LiteralPath $dashSigningFile)) {
    if (Test-Path -LiteralPath $dashKeystore) { throw 'Signing key exists; restore its existing signing configuration before building.' }
    $dashBytes = [byte[]]::new(32)
    [Security.Cryptography.RandomNumberGenerator]::Fill($dashBytes)
    @{ alias='dunedash'; password=[Convert]::ToHexString($dashBytes) } | ConvertTo-Json | Set-Content -LiteralPath $dashSigningFile -Encoding utf8
}
$dashSigning = Get-Content -LiteralPath $dashSigningFile -Raw | ConvertFrom-Json
$env:DUNE_KEY_PASSWORD = $dashSigning.password
if (!(Test-Path -LiteralPath $dashKeystore)) {
    & (Join-Path $JavaSdk 'bin\keytool.exe') -genkeypair -noprompt -keystore $dashKeystore -alias $dashSigning.alias -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Dune Dash,O=Dune Games,C=SA' -storepass:env DUNE_KEY_PASSWORD -keypass:env DUNE_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'Could not create signing key.' }
}
$dashOriginalSettings = [IO.File]::ReadAllBytes($dashSettingsPath)
$dashPreviousJava = $env:JAVA_HOME
try {
    $dashSettings = [Text.Encoding]::UTF8.GetString($dashOriginalSettings)
    $dashJavaPath = $JavaSdk.Replace('\','/')
    $dashSdkPath = $AndroidSdk.Replace('\','/')
    $dashSettings = [regex]::Replace($dashSettings, '(?m)^export/android/java_sdk_path = .*$', ('export/android/java_sdk_path = "' + $dashJavaPath + '"'))
    $dashSettings = [regex]::Replace($dashSettings, '(?m)^export/android/android_sdk_path = .*$', ('export/android/android_sdk_path = "' + $dashSdkPath + '"'))
    [IO.File]::WriteAllText($dashSettingsPath, $dashSettings, [Text.UTF8Encoding]::new($false))
    $env:JAVA_HOME = $JavaSdk
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $dashKeystore
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $dashSigning.alias
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $dashSigning.password
    $dashPreset = if ($Qa) { 'Android QA' } else { 'Android' }
    if ($Offline) { $dashPreset = 'Android Offline' }
    & $Godot --headless --path $dashProject --export-release $dashPreset $dashOutput
    if ($LASTEXITCODE -ne 0) { throw 'Godot Android export failed.' }
    & (Join-Path $AndroidSdk 'build-tools\35.0.1\apksigner.bat') verify --verbose $dashOutput
    if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
    & (Join-Path $AndroidSdk 'build-tools\35.0.1\zipalign.exe') -c -P 16 -v 4 $dashOutput | Select-Object -Last 1
    if ($LASTEXITCODE -ne 0) { throw 'APK alignment verification failed.' }
    if (!$Qa -and !$Offline) {
        Copy-Item -LiteralPath $dashOutput -Destination (Join-Path $dashProject 'build\عداء-الواحة.apk')
        Copy-Item -LiteralPath $dashOutput -Destination (Join-Path $dashProject ('build\عداء-الواحة-'+$dashVersion+'.apk'))
    }
    Get-Item -LiteralPath $dashOutput | Select-Object FullName,Length
} finally {
    [IO.File]::WriteAllBytes($dashSettingsPath, $dashOriginalSettings)
    $env:JAVA_HOME = $dashPreviousJava
    Remove-Item Env:\DUNE_KEY_PASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:\GODOT_ANDROID_KEYSTORE_RELEASE_PATH -ErrorAction SilentlyContinue
    Remove-Item Env:\GODOT_ANDROID_KEYSTORE_RELEASE_USER -ErrorAction SilentlyContinue
    Remove-Item Env:\GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
}
