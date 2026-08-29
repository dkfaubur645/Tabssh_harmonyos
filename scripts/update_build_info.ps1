param(
  [string]$ProjectRoot = "",
  [string]$BuildTime = "",
  [ValidateSet("None", "Incremental", "Full")]
  [string]$VersionBump = "None"
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = Split-Path -Parent $PSScriptRoot
}
$ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot)
$appPath = Join-Path $ProjectRoot "AppScope\app.json5"
$modulePath = Join-Path $ProjectRoot "entry\src\main\module.json5"
$buildInfoPath = Join-Path $ProjectRoot "entry\src\main\ets\common\BuildInfo.ets"
if (-not (Test-Path -LiteralPath $appPath)) {
  throw "AppScope app.json5 was not found: $appPath"
}
if (-not (Test-Path -LiteralPath (Split-Path -Parent $buildInfoPath))) {
  throw "BuildInfo target directory was not found: $(Split-Path -Parent $buildInfoPath)"
}

$appJson = Get-Content -LiteralPath $appPath -Raw
$moduleJson = Get-Content -LiteralPath $modulePath -Raw
$versionNameMatch = [regex]::Match($appJson, '"versionName"\s*:\s*"([^"]+)"')
$versionCodeMatch = [regex]::Match($appJson, '"versionCode"\s*:\s*(\d+)')
if (-not $versionNameMatch.Success) {
  throw "versionName was not found in $appPath"
}
if (-not $versionCodeMatch.Success) {
  throw "versionCode was not found in $appPath"
}

$localNow = if ([string]::IsNullOrWhiteSpace($BuildTime)) { Get-Date } else { [DateTime]::Parse($BuildTime) }
$displayTime = $localNow.ToString("yyyy-MM-dd HH:mm:ss")
$timestamp = $localNow.ToString("yyyy-MM-ddTHH:mm:ss.fff")
$dailyIconNames = @("blue", "cyan", "purple", "green", "orange", "rose", "gray")
$dayNumber = [int][Math]::Floor(($localNow.Date.Ticks - 621355968000000000) / 864000000000)
$dailyIcon = "app_icon_dynamic_" + $dailyIconNames[[Math]::Abs($dayNumber) % $dailyIconNames.Count]
$appJson = [regex]::Replace($appJson, '("icon"\s*:\s*"\$media:)[^"]+("\s*)', "`${1}$dailyIcon`${2}", 1)
$moduleJson = [regex]::Replace($moduleJson, '("icon"\s*:\s*"\$media:)[^"]+("\s*)', "`${1}$dailyIcon`${2}")
$moduleJson = [regex]::Replace($moduleJson, '("startWindowIcon"\s*:\s*"\$media:)[^"]+("\s*)', "`${1}$dailyIcon`${2}")
Set-Content -LiteralPath $modulePath -Value $moduleJson -Encoding UTF8 -NoNewline
$versionName = $versionNameMatch.Groups[1].Value
$versionCode = [int]$versionCodeMatch.Groups[1].Value

if ($VersionBump -ne "None") {
  $versionMatch = [regex]::Match($versionName, '^(\d+)\.(\d+)\.(\d+)$')
  if (-not $versionMatch.Success) {
    throw "versionName must use major.minor.patch format before it can be incremented: $versionName"
  }
  $major = [int]$versionMatch.Groups[1].Value
  $minor = [int]$versionMatch.Groups[2].Value
  $patch = [int]$versionMatch.Groups[3].Value
  if ($VersionBump -eq "Full") {
    $minor++
    $patch = 0
  } else {
    $patch++
  }
  $versionName = "$major.$minor.$patch"
  $versionCode++
  $appJson = [regex]::Replace($appJson, '("versionName"\s*:\s*")[^"]+(")', "`${1}$versionName`${2}", 1)
  $appJson = [regex]::Replace($appJson, '("versionCode"\s*:\s*)\d+', "`${1}$versionCode", 1)
  Set-Content -LiteralPath $appPath -Value $appJson -Encoding UTF8 -NoNewline
}

$versionName = $versionName.Replace("'", "\'")

$lines = @(
  "export const APP_VERSION_NAME: string = '$versionName';",
  "export const APP_VERSION_CODE: number = $versionCode;",
  "export const BUILD_TIME: string = '$displayTime';",
  "export const BUILD_TIMESTAMP: string = '$timestamp';"
)
Set-Content -LiteralPath $buildInfoPath -Value $lines -Encoding UTF8
Write-Host ("Updated BuildInfo: version {0} ({1}), build time {2}" -f $versionName, $versionCode, $displayTime)
