# Windows 사용자별 DPAPI로 보호한 임의 비밀번호를 사용합니다.
[CmdletBinding(SupportsShouldProcess)]
param([switch]$RegisterExisting)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$config = Join-Path $root 'android\key.properties'
if ($env:OS -ne 'Windows_NT') { throw 'Windows 전용입니다.' }
$dir = Join-Path $env:USERPROFILE '.aromemo-signing'
$KeyPath = Join-Path $dir 'upload.p12'
$protectedFile = Join-Path $dir 'password.dpapi'
if (((Test-Path -LiteralPath $dir) -and -not $RegisterExisting) -or (Test-Path -LiteralPath $config) -or (Test-Path -LiteralPath (Join-Path $env:USERPROFILE 'aromemo-upload.jks'))) {
    throw '키 파일 또는 android\key.properties가 이미 있습니다. 기존 파일을 덮어쓰지 않습니다.'
}
$keytool = (Get-Command keytool.exe -ErrorAction SilentlyContinue).Source
if (-not $keytool) { $keytool = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr\bin\keytool.exe' }
if (-not (Test-Path -LiteralPath $keytool)) { throw 'JDK keytool을 찾을 수 없습니다.' }
if (-not $PSCmdlet.ShouldProcess($KeyPath, 'Android 업로드 키 준비 및 경로 등록')) { return }
if (-not $RegisterExisting) {
    $null = New-Item -ItemType Directory -Path $dir
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl = Get-Acl -LiteralPath $dir
    $acl.SetAccessRuleProtection($true, $false)
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow'))
    Set-Acl -LiteralPath $dir -AclObject $acl
    $random = [byte[]]::new(32)
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($random) } finally { $rng.Dispose() }
    $secret = ConvertTo-SecureString ([Convert]::ToBase64String($random)) -AsPlainText -Force
    [Array]::Clear($random, 0, $random.Length)
    ConvertFrom-SecureString $secret | Set-Content -LiteralPath $protectedFile -Encoding ascii
    $previous = $env:AROMEMO_UPLOAD_PASSWORD
    try {
        $env:AROMEMO_UPLOAD_PASSWORD = [Net.NetworkCredential]::new('', $secret).Password
        & $keytool -genkeypair -keystore $KeyPath -storetype PKCS12 -keyalg RSA -keysize 3072 -validity 10000 -alias upload -dname 'CN=Aromemo Upload' -storepass:env AROMEMO_UPLOAD_PASSWORD
        if ($LASTEXITCODE -ne 0) { throw '키 생성 실패' }
    } finally {
        $env:AROMEMO_UPLOAD_PASSWORD = $previous
        $secret.Dispose()
    }
}
$previous = $env:AROMEMO_UPLOAD_PASSWORD
$recovered = Get-Content -LiteralPath $protectedFile | ConvertTo-SecureString
try {
    $env:AROMEMO_UPLOAD_PASSWORD = [Net.NetworkCredential]::new('', $recovered).Password
    & $keytool '-J-Duser.language=en' '-J-Duser.country=US' -list -v -keystore $KeyPath -alias upload -storepass:env AROMEMO_UPLOAD_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw '키 확인 실패' }
} finally {
    $env:AROMEMO_UPLOAD_PASSWORD = $previous
    $recovered.Dispose()
}
# Java Properties의 비 ASCII 문자는 \uXXXX로 이스케이프합니다. 비밀번호는 기록하지 않습니다.
$escaped = -join @(foreach ($c in $KeyPath.Replace('\','/').ToCharArray()) {
    if ([int]$c -gt 127) { '\u{0:X4}' -f [int]$c } else { $c }
})
$stream = [IO.File]::Open($config, 'CreateNew', 'Write', 'None')
try {
    $bytes = [Text.Encoding]::ASCII.GetBytes("storeFile=$escaped"+[Environment]::NewLine+"keyAlias=upload"+[Environment]::NewLine)
    $stream.Write($bytes, 0, $bytes.Length)
} finally { $stream.Dispose() }
Write-Output '업로드 키를 생성했습니다. 키 파일과 비밀번호를 별도로 안전하게 백업하세요.'
