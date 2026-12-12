# 출시 빌드 명령 하나로 고정합니다.
#
#   tool\build_release.ps1                 폰 테스트용 APK(최근 갤럭시·픽셀 = arm64)
#   tool\build_release.ps1 -Copy D:\폴더    만든 APK를 그 폴더에 복사
#   tool\build_release.ps1 -Store          Play 스토어에 올릴 AAB(업로드 키가 있어야 함)
#
# 코드 이름을 숨기고(--obfuscate) 크기를 줄입니다. 오류 보고를 다시 읽으려면 symbols\ 폴더가 꼭 필요하니
# 스토어에 올린 버전의 폴더는 지우지 말고 따로 백업해 두세요(깃에는 올리지 않음).
param([switch]$Store, [string]$Copy = '')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
    if (-not $flutter) { $flutter = Join-Path $env:USERPROFILE 'dev\flutter\bin\flutter.bat' }
    if (-not (Test-Path $flutter)) { throw 'Flutter를 찾을 수 없습니다.' }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { $env:Path = 'C:\Program Files\Git\cmd;' + $env:Path }

    $version = ((Get-Content pubspec.yaml -Encoding UTF8 | Select-String '^version:\s*(\S+)').Matches[0].Groups[1].Value)
    $commit = (git rev-parse --short HEAD)
    $hasKey = Test-Path 'android\key.properties'
    if (git status --porcelain -- lib assets android pubspec.yaml) {
        if ($Store) { throw '커밋하지 않은 변경이 있습니다. 커밋한 뒤 스토어용 빌드를 만드세요.' }
        Write-Warning '커밋하지 않은 변경이 들어간 빌드입니다.'
        $commit = "$commit-dirty"
    }
    if ($Store -and -not $hasKey) {
        throw '업로드 키(android\key.properties)가 없어 스토어용 빌드를 만들 수 없습니다.'
    }
    if (-not $hasKey) { Write-Warning '업로드 키가 없어 디버그 키로 서명합니다(폰 테스트용, 스토어 업로드 불가).' }

    $kind = if ($Store) { 'store' } else { 'test' }
    $symbols = "symbols\$version-$commit-$kind"
    $common = @('--release', '--obfuscate', "--split-debug-info=$symbols")
    if ($Store) {
        & $flutter build appbundle @common
        $out = 'build\app\outputs\bundle\release\app-release.aab'
    } else {
        & $flutter build apk @common --target-platform android-arm64
        $out = 'build\app\outputs\flutter-apk\app-release.apk'
    }
    if ($LASTEXITCODE -ne 0) { throw "빌드 실패(코드 $LASTEXITCODE)" }

    $ext = [IO.Path]::GetExtension($out)
    $name = "Aromemo-$version-$commit-$kind$ext" -replace '\+', '_'
    if ($Copy) {
        $out = (Copy-Item $out (Join-Path $Copy $name) -PassThru).FullName
    }
    '{0}  ({1:N1} MB)' -f (Resolve-Path $out), ((Get-Item $out).Length / 1MB)
    "오류 해독용 파일: $symbols"
} finally {
    Pop-Location
}
