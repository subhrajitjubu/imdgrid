# IMD Rainfall Downloader
# Downloads gridded rainfall NetCDF files from IMD Pune
# Supports 1° (rainfallone.php) and 0.25° (RF25.php) datasets
#
# Usage examples:
#   .\imd_rainfall_download.ps1 -Years 2013
#   .\imd_rainfall_download.ps1 -Years 2013,2014,2015 -Resolution 1
#   .\imd_rainfall_download.ps1 -StartYear 1901 -EndYear 2024 -Resolution 0.25 -OutDir "C:\imd_data"

param(
    [int[]]   $Years,                      # One or more years: -Years 2013,2014
    [int]     $StartYear,                  # Range start: -StartYear 1901
    [int]     $EndYear,                    # Range end:   -EndYear 2024
    [ValidateSet("1","0.25")]
    [string]  $Resolution = "0.25",        # Grid resolution
    [string]  $OutDir     = ".",           # Output directory
    [int]     $Sleep      = 1              # Seconds between requests
)

# ── Build year list ──────────────────────────────────────────────────────────
$YearList = @()

if ($Years) {
    $YearList += $Years
}

if ($StartYear -and $EndYear) {
    if ($StartYear -gt $EndYear) {
        Write-Error "StartYear must be <= EndYear"; exit 1
    }
    $YearList += $StartYear..$EndYear
}

if ($YearList.Count -eq 0) {
    Write-Host @"
IMD Rainfall Downloader

Parameters:
  -Years      INT[]    One or more years          e.g. -Years 2013,2014,2015
  -StartYear  INT      Range start year           e.g. -StartYear 1901
  -EndYear    INT      Range end year             e.g. -EndYear 2024
  -Resolution STRING   1 or 0.25 (default: 0.25)
  -OutDir     STRING   Output directory (default: current)
  -Sleep      INT      Seconds between requests (default: 1)

Examples:
  .\imd_rainfall_download.ps1 -Years 2013
  .\imd_rainfall_download.ps1 -Years 2013,2014,2015 -Resolution 1
  .\imd_rainfall_download.ps1 -StartYear 1901 -EndYear 2024 -Resolution 0.25 -OutDir C:\imd_data
  .\imd_rainfall_download.ps1 -StartYear 2010 -EndYear 2020 -Years 1990,1995 -Resolution 0.25
"@
    exit 0
}

# Remove duplicates and sort
$YearList = $YearList | Sort-Object -Unique

# ── Setup ────────────────────────────────────────────────────────────────────
if (-not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir | Out-Null
}

$OutDir = Resolve-Path $OutDir

# Common headers
$Headers = @{
    "Accept"                    = "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8"
    "Accept-Language"           = "en-US,en;q=0.9"
    "Cache-Control"             = "no-cache"
    "DNT"                       = "1"
    "Pragma"                    = "no-cache"
    "Sec-Fetch-Dest"            = "document"
    "Sec-Fetch-Mode"            = "navigate"
    "Sec-Fetch-Site"            = "same-origin"
    "Sec-Fetch-User"            = "?1"
    "Upgrade-Insecure-Requests" = "1"
    "User-Agent"                = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"
}

$Cookie = "ext_name=ojplmecpdpgccookcobabopnaifgidhf"

# ── Summary header ───────────────────────────────────────────────────────────
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Write-Host "IMD Rainfall Downloader"
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Write-Host "Resolution : $Resolution°"
Write-Host "Years      : $($YearList -join ', ')"
Write-Host "Output dir : $OutDir"
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ── Download function ────────────────────────────────────────────────────────
$Failed = @()

function Download-Year {
    param([int]$Year)

    if ($Resolution -eq "1") {
        $Url     = "https://www.imdpune.gov.in/cmpg/Griddata/rainfallone.php"
        $Payload = "rainone=$Year"
        $OutFile = Join-Path $OutDir "rainfall_1deg_$Year.nc"
        $Label   = "[1°]"
        $Origin  = "https://www.imdpune.gov.in"
        $Referer = "https://www.imdpune.gov.in/"
    } else {
        $Url     = "https://imdpune.gov.in/cmpg/Griddata/RF25.php"
        $Payload = "RF25=$Year"
        $OutFile = Join-Path $OutDir "rainfall_025deg_$Year.nc"
        $Label   = "[0.25°]"
        $Origin  = "https://imdpune.gov.in"
        $Referer = "https://imdpune.gov.in/"
    }

    $Headers["Origin"]  = $Origin
    $Headers["Referer"] = $Referer

    Write-Host -NoNewline "$Label $Year → $(Split-Path $OutFile -Leaf) ... "

    try {
        # Use curl.exe (ships with Windows 10+) to handle cookies and raw POST cleanly
        $result = & curl.exe -s `
            -o $OutFile `
            -w "%{http_code}" `
            -X POST `
            -H "Accept: $($Headers['Accept'])" `
            -H "Accept-Language: $($Headers['Accept-Language'])" `
            -H "Cache-Control: $($Headers['Cache-Control'])" `
            -H "Content-Type: application/x-www-form-urlencoded" `
            -H "DNT: $($Headers['DNT'])" `
            -H "Origin: $Origin" `
            -H "Pragma: $($Headers['Pragma'])" `
            -H "Referer: $Referer" `
            -H "Sec-Fetch-Dest: $($Headers['Sec-Fetch-Dest'])" `
            -H "Sec-Fetch-Mode: $($Headers['Sec-Fetch-Mode'])" `
            -H "Sec-Fetch-Site: $($Headers['Sec-Fetch-Site'])" `
            -H "Sec-Fetch-User: $($Headers['Sec-Fetch-User'])" `
            -H "Upgrade-Insecure-Requests: $($Headers['Upgrade-Insecure-Requests'])" `
            -H "User-Agent: $($Headers['User-Agent'])" `
            -b $Cookie `
            --data-raw $Payload `
            $Url

        $HttpCode = $result.Trim()
        $Size     = (Get-Item $OutFile -ErrorAction SilentlyContinue).Length

        if ($HttpCode -eq "200" -and $Size -gt 0) {
            Write-Host "OK ($Size bytes)" -ForegroundColor Green
        } else {
            Write-Host "FAILED (HTTP $HttpCode, $Size bytes)" -ForegroundColor Red
            Remove-Item $OutFile -ErrorAction SilentlyContinue
            return $false
        }
    } catch {
        Write-Host "ERROR: $_" -ForegroundColor Red
        Remove-Item $OutFile -ErrorAction SilentlyContinue
        return $false
    }

    return $true
}

# ── Main loop ────────────────────────────────────────────────────────────────
foreach ($Year in $YearList) {
    $ok = Download-Year -Year $Year
    if (-not $ok) { $Failed += $Year }
    if ($Year -ne $YearList[-1]) { Start-Sleep -Seconds $Sleep }
}

# ── Summary ──────────────────────────────────────────────────────────────────
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
$Succeeded = $YearList.Count - $Failed.Count
Write-Host "Done: $Succeeded/$($YearList.Count) files downloaded to $OutDir"

if ($Failed.Count -gt 0) {
    Write-Host "Failed years: $($Failed -join ', ')" -ForegroundColor Red
    exit 1
}
