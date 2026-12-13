# 앱에서 수집한 위치를 사용하지 않는 개발용 연결 점검. 서울 고정 좌표로 1회만 조회합니다.
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
$base = 'https://api.openweathermap.org/data/2.5/weather?lat=37.57&lon=126.98&units=metric'
if (-not $PSCmdlet.ShouldProcess($base,'OpenWeather Current Weather API')) { return }
$handler = [Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$client = [Net.Http.HttpClient]::new($handler)
$client.Timeout = [TimeSpan]::FromSeconds(10)
$client.MaxResponseContentBufferSize = 65536
$secure = Read-Host 'OpenWeather API key' -AsSecureString
try {
    $key = [Net.NetworkCredential]::new('', $secure).Password.Trim()
    if ($key.Length -eq 0) { throw 'Missing API key.' }
    $response = $client.GetAsync($base + '&appid=' + [Uri]::EscapeDataString($key)).GetAwaiter().GetResult()
    if ([int]$response.StatusCode -ne 200) {
        Write-Warning ('HTTP {0}. Check API activation and quota.' -f [int]$response.StatusCode)
        throw 'Request failed.'
    }
    $current = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if ($null -eq $current.main.temp -or $null -eq $current.main.humidity -or
        $null -eq $current.wind.speed -or $null -eq $current.weather[0].id -or
        $null -eq $current.dt -or $current.main.humidity -lt 0 -or $current.main.humidity -gt 100 -or
        $current.wind.speed -lt 0) { throw 'Missing or invalid measurements.' }
    [pscustomobject]@{
        City = 'Seoul (fixed sample)'
        TimeUTC = [DateTimeOffset]::FromUnixTimeSeconds($current.dt).UtcDateTime
        TempC = $current.main.temp
        Humidity = $current.main.humidity
        WindKmh = [math]::Round(($current.wind.speed * 3.6), 2)
        ConditionId = $current.weather[0].id
    }
} catch {
    throw 'Could not validate the response. No API key or request URL was printed.'
} finally {
    $key = $null
    $secure.Dispose()
    if ($response) { $response.Dispose() }
    $client.Dispose()
}
