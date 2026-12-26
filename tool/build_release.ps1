# 출시 빌드 명령 하나로 고정합니다.
#
#   tool\build_release.ps1                 폰 테스트용 APK(최근 갤럭시·픽셀 = arm64)
#   tool\build_release.ps1 -BillingTest    Test Store 전용 디버그 APK(난독화·심벌 없음)
#   tool\build_release.ps1 -Copy D:\폴더    만든 APK를 그 폴더에 복사
#   tool\build_release.ps1 -Store          Play 스토어에 올릴 AAB(업로드 키가 있어야 함)
#   tool\build_release.ps1 -ClosedTest     Play 비공개 테스트용 AAB(업로드 키 서명, 광고는 Google 테스트 ID).
#                                          버전 이름 끝에 -closedtest가 붙습니다. 프로덕션으로 승격하지 말고
#                                          정식 출시는 버전 코드를 올려 -Store로 새로 만드세요.
#
# 코드 이름을 숨기고(--obfuscate) 크기를 줄입니다. 오류 보고를 다시 읽으려면 symbols\ 폴더가 꼭 필요하니
# 스토어에 올린 버전의 폴더는 지우지 말고 따로 백업해 두세요(깃에는 올리지 않음).
param([switch]$Store, [string]$Copy = '', [switch]$BillingTest, [switch]$ClosedTest)

$ErrorActionPreference = 'Stop'
if (@($BillingTest, $Store, $ClosedTest | Where-Object { $_ }).Count -gt 1) {
    throw 'BillingTest, Store, ClosedTest는 하나만 고르세요.'
}
# 업로드 키로 서명하는 AAB(정식 출시 또는 비공개 테스트)
$bundle = $Store -or $ClosedTest
$root = Split-Path $PSScriptRoot -Parent
$previousStoreBuild = $env:AROMEMO_STORE_BUILD
$previousPassword = $env:AROMEMO_UPLOAD_PASSWORD
$previousClosedTest = $env:AROMEMO_CLOSED_TEST
Push-Location $root
try {
    $env:AROMEMO_STORE_BUILD = if ($bundle) { '1' } else { '0' }
    $env:AROMEMO_CLOSED_TEST = if ($ClosedTest) { '1' } else { '0' }
    $flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
    if (-not $flutter) { $flutter = Join-Path $env:USERPROFILE 'dev\flutter\bin\flutter.bat' }
    if (-not (Test-Path $flutter)) { throw 'Flutter를 찾을 수 없습니다.' }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { $env:Path = 'C:\Program Files\Git\cmd;' + $env:Path }

    $version = ((Get-Content pubspec.yaml -Encoding UTF8 | Select-String '^version:\s*(\S+)').Matches[0].Groups[1].Value)
    $commit = (git rev-parse --short HEAD)
    $hasKey = Test-Path 'android\key.properties'
    if (git status --porcelain -- lib assets android pubspec.yaml pubspec.lock tool/build_release.ps1) {
        if ($bundle) { throw '커밋하지 않은 변경이 있습니다. 커밋한 뒤 스토어용 빌드를 만드세요.' }
        Write-Warning '커밋하지 않은 변경이 들어간 빌드입니다.'
        $commit = "$commit-dirty"
    }
    $localProps = 'android\local.properties'
    if ($BillingTest -or $bundle) {
        $property = if ($BillingTest) { 'revenuecat.testStoreKey' } else { 'revenuecat.playKey' }
        $prefix = if ($BillingTest) { 'test_' } else { 'goog_' }
        $pattern = '^\s*' + [regex]::Escape($property) + '\s*=\s*(\S*)\s*$'
        $lines = @(Select-String -LiteralPath $localProps -Pattern $pattern -CaseSensitive -Encoding UTF8)
        if ($lines.Count -ne 1) { throw "android\local.properties의 $property 설정을 확인하세요." }
        $key = $lines[0].Matches[0].Groups[1].Value
        if ($key -cnotmatch ('^' + $prefix + '[a-zA-Z0-9_-]+$')) {
            throw "$property 값의 형식이 잘못되었습니다."
        }
        $define = "AROMEMO_RC_KEY=$key"
        $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($define))
    }
    if ($Store) {
        $bannerPattern = '^\s*admob\.bannerUnitId\s*=\s*(\S*)\s*$'
        $bannerLines = @(Select-String -LiteralPath $localProps -Pattern $bannerPattern -CaseSensitive -Encoding UTF8)
        if ($bannerLines.Count -ne 1) { throw 'android\local.properties의 admob.bannerUnitId 설정을 확인하세요.' }
        $bannerUnitId = $bannerLines[0].Matches[0].Groups[1].Value
        if ($bannerUnitId -cnotmatch '^ca-app-pub-\d{16}/\d{10}$') {
            throw 'admob.bannerUnitId 값의 형식이 잘못되었습니다.'
        }
        if ($bannerUnitId -cmatch '^ca-app-pub-3940256099942544/') {
            throw '스토어 빌드에는 테스트 광고 단위 ID를 쓸 수 없습니다.'
        }
        $bannerDefine = "AROMEMO_ADMOB_BANNER=$bannerUnitId"
        $bannerEncoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($bannerDefine))
    }
    if ($bundle -and -not $hasKey) {
        throw '업로드 키(android\key.properties)가 없어 스토어용 빌드를 만들 수 없습니다.'
    }
    $hasNaverSecret = (Test-Path -LiteralPath $localProps -PathType Leaf) -and
        (Select-String -Quiet -LiteralPath $localProps -Pattern '^\s*naver\.clientSecret\s*=\s*\S')
    if (-not $hasNaverSecret) {
        throw '네이버 Client Secret을 android\local.properties에 넣어 주세요.'
    }
    if (-not $bundle) {
        Write-Warning '기존 테스트 앱을 업데이트할 수 있도록 디버그 키로 서명합니다.'
        $env:AROMEMO_UPLOAD_PASSWORD = $null
    } elseif (-not $previousPassword -and
        -not (Select-String -Quiet -LiteralPath 'android\key.properties' -Pattern '^\s*storePassword\s*=\s*\S')) {
        $protectedFile = Join-Path $env:USERPROFILE '.aromemo-signing\password.dpapi'
        $secret = if (Test-Path -LiteralPath $protectedFile) {
            Get-Content -LiteralPath $protectedFile | ConvertTo-SecureString
        } else { Read-Host '업로드 키 비밀번호' -AsSecureString }
        $env:AROMEMO_UPLOAD_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
        $secret.Dispose()
        if (-not $env:AROMEMO_UPLOAD_PASSWORD) { throw '비밀번호가 필요합니다.' }
    }

    $kind = if ($Store) { 'store' } elseif ($ClosedTest) { 'closedtest' } elseif ($BillingTest) { 'billingtest' } else { 'test' }
    $symbols = "symbols\$version-$commit-$kind-$(Get-Date -Format 'yyyyMMdd-HHmmss-fff')"
    $common = @('--release', '--obfuscate', "--split-debug-info=$symbols")
    if ($Store) { $common += "--dart-define=AROMEMO_USAGE_MAJOR=$($version.Split('.')[0])" }
    if ($bundle -or $BillingTest) {
        # Gradle 오류에 포함될 수 있는 원본 인자와 인코딩된 인자를 모두 가린다.
        $redact = {
            $line = "$_".Replace($key, '[redacted]').Replace($encoded, '[redacted]')
            if ($Store) {
                $line = $line.Replace($bannerUnitId, '[redacted]').Replace($bannerEncoded, '[redacted]')
            }
            $line
        }
        try {
            $ErrorActionPreference = 'Continue'
            if ($BillingTest) {
                & $flutter build apk --debug --target-platform android-arm64 "--dart-define=$define" --dart-define=AROMEMO_BILLING_TEST=true 2>&1 | ForEach-Object $redact
                $out = 'build\app\outputs\flutter-apk\app-debug.apk'
            } elseif ($ClosedTest) {
                # 배너 ID를 넘기지 않으면 앱은 Google 테스트 배너만 씁니다(lib/core/ads/ad_config.dart).
                $closedName = ($version -split '\+')[0] + '-closedtest'
                & $flutter build appbundle @common "--dart-define=$define" "--build-name=$closedName" 2>&1 | ForEach-Object $redact
                $out = 'build\app\outputs\bundle\release\app-release.aab'
            } else {
                & $flutter build appbundle @common "--dart-define=$define" "--dart-define=$bannerDefine" 2>&1 | ForEach-Object $redact
                $out = 'build\app\outputs\bundle\release\app-release.aab'
            }
        } finally {
            $ErrorActionPreference = 'Stop'
        }
    } else {
        & $flutter build apk @common --target-platform android-arm64 --dart-define=AROMEMO_TEST_REPORT=true
        $out = 'build\app\outputs\flutter-apk\app-release.apk'
    }
    if ($LASTEXITCODE -ne 0) { throw "빌드 실패(코드 $LASTEXITCODE)" }
    if (-not (Test-Path -LiteralPath $out -PathType Leaf)) { throw '빌드 결과를 찾을 수 없습니다.' }
    if (-not $BillingTest) {
        # 앱이 켜질 때 리플렉션으로 만드는 클래스의 생성자를 R8이 지우면 앱이 열리지 않습니다.
        $usage = Resolve-Path -LiteralPath 'build\app\outputs\mapping\release\usage.txt'
        $class = ''
        foreach ($line in [IO.File]::ReadLines($usage.Path)) {
            if ($line -notmatch '^\s') {
                $class = $line
            } elseif ($class -match 'Database_Impl:$|\.\w+InputMerger:$' -and $line -match ' void <init>\(\)$') {
                throw "R8이 앱 시작에 필요한 생성자를 지웠습니다: $class android\app\proguard-rules.pro를 확인하세요."
            }
        }
    }
    if ($bundle) {
        # 정식 AAB에는 실제 광고 앱 ID만, 비공개 테스트 AAB에는 Google 테스트 앱 ID만 들어갔는지 확인합니다.
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $aab = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $out).Path)
        try {
            $entry = $aab.GetEntry('base/manifest/AndroidManifest.xml')
            if (-not $entry) { throw 'AAB에서 매니페스트를 찾을 수 없습니다.' }
            $reader = [IO.BinaryReader]::new($entry.Open())
            try { $bytes = $reader.ReadBytes([int]$entry.Length) } finally { $reader.Dispose() }
            $text = [Text.Encoding]::UTF8.GetString($bytes)
            $hasTestAds = $text.Contains('ca-app-pub-3940256099942544~')
            if ($ClosedTest -and -not $hasTestAds) { throw '비공개 테스트 AAB에 Google 테스트 광고 앱 ID가 없습니다.' }
            if ($ClosedTest -and -not $text.Contains('-closedtest')) { throw '비공개 테스트 AAB의 버전 이름을 확인하세요.' }
            if ($Store -and $hasTestAds) { throw '스토어 AAB에 테스트 광고 앱 ID가 들어갔습니다.' }
            if ($Store -and $text.Contains('-closedtest')) { throw '스토어 AAB에 비공개 테스트 버전 이름이 들어갔습니다.' }
        } finally {
            $aab.Dispose()
        }
    } else {
        # Flutter나 Gradle이 바뀌어도 실제 APK에 ARM64 라이브러리만 압축됐는지 확인합니다.
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $apk = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $out).Path)
        try {
            $libraries = if ($BillingTest) { 'libflutter.so' } else { 'libapp.so', 'libflutter.so' }
            foreach ($name in $libraries) {
                $entry = $apk.GetEntry("lib/arm64-v8a/$name")
                if (-not $entry -or $entry.CompressedLength -ge $entry.Length) {
                    throw "ARM64 라이브러리나 압축 설정을 확인하세요: $name"
                }
            }
            if ($apk.Entries.FullName -like 'lib/*/*.so' | Where-Object { $_ -notlike 'lib/arm64-v8a/*' }) {
                throw '테스트 APK에 ARM64 이외의 라이브러리가 포함됐습니다.'
            }
        } finally {
            $apk.Dispose()
        }
    }
    if (-not $BillingTest) {
        Get-FileHash -LiteralPath $out -Algorithm SHA256 |
            Select-Object -ExpandProperty Hash | Set-Content -LiteralPath (Join-Path $symbols 'SHA256.txt') -Encoding ascii
    }

    $ext = [IO.Path]::GetExtension($out)
    $name = "Aromemo-$version-$commit-$kind$ext" -replace '\+', '_'
    if ($BillingTest -and -not $Copy) { $Copy = Split-Path -Parent $out }
    if ($Copy) {
        $out = (Copy-Item $out (Join-Path $Copy $name) -PassThru).FullName
    }
    '{0}  ({1:N1} MB)' -f (Resolve-Path $out), ((Get-Item $out).Length / 1MB)
    if (-not $BillingTest) { "오류 해독용 파일: $symbols" }
} finally {
    $env:AROMEMO_STORE_BUILD = $previousStoreBuild
    $env:AROMEMO_UPLOAD_PASSWORD = $previousPassword
    $env:AROMEMO_CLOSED_TEST = $previousClosedTest
    Pop-Location
}
