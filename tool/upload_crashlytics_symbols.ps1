# Run after tool/build_release.ps1, using the exact symbol directory it printed.
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][string]$Symbols)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$dir = (Resolve-Path -LiteralPath $Symbols).Path
if ((Split-Path $dir -Parent) -ne (Join-Path $root 'symbols')) {
    throw 'Expected a single build directory inside symbols/.'
}
$files = @(Get-ChildItem -LiteralPath $dir -File -Filter 'app.android-*.symbols')
if (!$files.Count -or !(Test-Path -LiteralPath (Join-Path $dir 'SHA256.txt'))) {
    throw 'No completed Android build here.'
}
$config = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root 'android/app/google-services.json') |
    ConvertFrom-Json
$client = @($config.client | Where-Object { $_.client_info.android_client_info.package_name -ceq 'com.aromemo.app' })
$appId = $client.client_info.mobilesdk_app_id
if ($client.Count -ne 1 -or $config.project_info.project_id -cne 'aromemo' -or $appId -notmatch '^1:\d+:android:[a-f0-9]+$') {
    throw 'Expected the Aromemo Android Firebase configuration.'
}

# Use the same Breakpad generator as firebase crashlytics:symbols:upload.
# The Android Gradle plugin already downloads this tool, so Node.js is optional.
$gradle = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { Join-Path $env:USERPROFILE '.gradle' }
$version = '3.0.8'
$cache = Join-Path $gradle "caches/modules-2/files-2.1/com.google.firebase/firebase-crashlytics-buildtools/$version"
$tool = Get-ChildItem -LiteralPath $cache -Recurse -File -Filter "firebase-crashlytics-buildtools-$version.jar" |
    Select-Object -First 1
if (!$tool) { throw 'Build the Android app before uploading symbols.' }
$java = Join-Path $env:ProgramFiles 'Android/Android Studio/jbr/bin/java.exe'
if (!(Test-Path -LiteralPath $java)) { $java = (Get-Command java.exe).Source }
$out = Join-Path $root ('build/crashlytics-symbols/' + [guid]::NewGuid().ToString())
$common = @('-jar', $tool.FullName, '-symbolGenerator', 'breakpad', '-symbolFileCacheDir', $out)
foreach ($file in $files) {
    & $java @common -generateNativeSymbols -unstrippedLibrary $file.FullName
    if ($LASTEXITCODE -ne 0) { throw 'Crashlytics symbol generation failed.' }
}
$generated = @(Get-ChildItem -LiteralPath $out -File -Filter '*.sym')
if ($generated.Count -ne $files.Count) { throw 'Unexpected number of Breakpad files.' }

# Sanitize only the fresh Breakpad output. The original ELF files stay local.
$dart = (Get-Command dart.bat -ErrorAction SilentlyContinue).Source
if (!$dart) { $dart = Join-Path $env:USERPROFILE 'dev/flutter/bin/dart.bat' }
& $dart (Join-Path $PSScriptRoot 'crashlytics_symbols.dart') prepare $out
if ($LASTEXITCODE -ne 0) { throw 'Symbol privacy check failed. Nothing was uploaded.' }

# Buildtools consumes its upload cache. Keep sanitized maps for offline decoding.
$archive = Join-Path $dir 'breakpad'
[void][IO.Directory]::CreateDirectory($archive)
foreach ($file in $generated) {
    [IO.File]::Copy($file.FullName, (Join-Path $archive $file.Name), $true)
}
Write-Output "Sanitized maps: $archive"
if ($PSCmdlet.ShouldProcess("aromemo / Android / $dir", 'Upload generated symbols to Firebase Crashlytics')) {
    & $java @common -uploadNativeSymbols -googleAppId $appId
    if ($LASTEXITCODE -ne 0) { throw 'Crashlytics symbol upload failed.' }
    Write-Output "Uploaded symbols for $($files.Count) Android architecture(s)."
}
