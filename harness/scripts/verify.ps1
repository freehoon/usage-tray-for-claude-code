<#
.SYNOPSIS
  Automated verification gates G1-G7 (see harness/verification-checklist.md).
.DESCRIPTION
  G1 build | G2 unit tests | G3 snapshots | G4 pixel compare vs reference
  G5 package (publish + installer + published exe working set, NFR-04) | G6 live self-test | G7 secret scan
  G5 briefly shows the main window of a fixture instance (about 3 seconds) to measure memory.
  Writes harness/out/verify-result.json and prints a summary. Exit 0 = no FAIL.
  App data (settings/cache/logs) is redirected to harness/out/data, so the user's real
  settings are not touched. The live self-test makes ONE call to the usage API.
.EXAMPLE
  .\verify.ps1                 # everything
  .\verify.ps1 -SkipLive       # no network call (G6 = SKIP)
  .\verify.ps1 -SkipPackage    # faster; G6 then uses the Release build
#>
param(
    [switch]$SkipLive,
    [switch]$SkipPackage
)
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = "Continue"

$dataDir = Join-Path $OutDir "data"
$snapDir = Join-Path $OutDir "snapshots"
New-Item -ItemType Directory -Force $OutDir, $dataDir, $snapDir | Out-Null
$env:CLAUDE_USAGE_TRAY_DATA_DIR = $dataDir

$gates = New-Object System.Collections.ArrayList
function Add-Gate([string]$Id, [string]$Name, [string]$Status, [string]$Detail, [double]$Seconds) {
    [void]$gates.Add([ordered]@{ id = $Id; name = $Name; status = $Status; detail = $Detail; seconds = [Math]::Round($Seconds, 1) })
    $color = switch ($Status) { "PASS" { "Green" } "FAIL" { "Red" } "BLOCKED" { "Yellow" } default { "DarkGray" } }
    Write-Host ("[{0}] {1} {2} - {3}" -f $Status, $Id, $Name, $Detail) -ForegroundColor $color
}
function Measure-Block([scriptblock]$Block) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $result = & $Block
    $sw.Stop()
    return @{ Result = $result; Seconds = $sw.Elapsed.TotalSeconds }
}
function Get-WorkingSetMB([System.Diagnostics.Process]$P) {
    $P.Refresh()
    if ($P.HasExited) { return -1 }
    return [int][Math]::Round($P.WorkingSet64 / 1MB)
}

$dotnet = Get-Dotnet

# ---------------- G1 build ----------------
Write-Step "G1 build"
$m = Measure-Block { & $dotnet build (Join-Path $Root "ClaudeUsageTray.sln") -c Release --nologo -v q 2>&1 | Out-String }
$buildOk = ($LASTEXITCODE -eq 0)
$warnings = ([regex]::Matches($m.Result, "warning [A-Z]+\d+")).Count
Add-Gate "G1" "Build (Release)" ($(if ($buildOk) { "PASS" } else { "FAIL" })) "exit=$LASTEXITCODE warnings=$warnings" $m.Seconds
if (-not $buildOk) { Write-Host $m.Result }

# ---------------- G2 tests ----------------
Write-Step "G2 unit tests"
$m = Measure-Block { & $dotnet test (Join-Path $Root "tests\ClaudeUsageTray.Core.Tests\ClaudeUsageTray.Core.Tests.csproj") -c Release --no-build --nologo `
        --logger "trx;LogFileName=core-tests.trx" --results-directory (Join-Path $OutDir "test-results") 2>&1 | Out-String }
$testOk = ($LASTEXITCODE -eq 0)
$summary = ($m.Result -split "`n" | Where-Object { $_ -match "(Passed!|Failed!)" } | Select-Object -Last 1)
Add-Gate "G2" "Unit tests" ($(if ($testOk) { "PASS" } else { "FAIL" })) ("" + $summary).Trim() $m.Seconds
if (-not $testOk) { Write-Host $m.Result }

# ---------------- G3 snapshots ----------------
Write-Step "G3 snapshots"
$exe = Get-ReleaseExe
$fixtures = Join-Path $Root "harness\fixtures"
$common = @("--now", "2026-12-03T13:00:00+09:00", "--tz", "Korea Standard Time")
$snaps = @(
    @{ name = "card";                  args = @("--target", "card",   "--fixture", "$fixtures\usage-reference-image.json") },
    @{ name = "flyout";                args = @("--target", "flyout", "--fixture", "$fixtures\usage-reference-image.json") },
    @{ name = "main";                  args = @("--target", "main",   "--fixture", "$fixtures\usage-reference-image.json") },
    @{ name = "card-live";             args = @("--target", "card",   "--fixture", "$fixtures\usage-live-2026-12-03.json") },
    @{ name = "card-critical";         args = @("--target", "card",   "--fixture", "$fixtures\usage-critical.json") },
    @{ name = "card-legacy";           args = @("--target", "card",   "--fixture", "$fixtures\usage-legacy.json") },
    @{ name = "card-empty";            args = @("--target", "card",   "--fixture", "$fixtures\usage-empty.json") },
    @{ name = "flyout-token-expired";  args = @("--target", "flyout", "--fixture", "$fixtures\usage-live-2026-12-03.json", "--simulate", "TokenExpired") },
    @{ name = "main-not-logged-in";    args = @("--target", "main",   "--simulate", "NotLoggedIn") },
    @{ name = "card-rate-limited";     args = @("--target", "card",   "--fixture", "$fixtures\usage-live-2026-12-03.json", "--simulate", "RateLimited") },
    @{ name = "traymenu";              args = @("--target", "traymenu") }
)
$snapFailures = @()
$sw = [System.Diagnostics.Stopwatch]::StartNew()
if (-not (Test-Path $exe)) {
    $snapFailures += "Release exe missing ($exe)"
} else {
    foreach ($s in $snaps) {
        $png = Join-Path $snapDir "$($s.name).png"
        $code = Invoke-App $exe (@("--snapshot", $png) + $s.args + $common)
        if ($code -ne 0 -or -not (Test-Path $png)) { $snapFailures += "$($s.name) (exit $code)" }
    }
}
$sw.Stop()
Add-Gate "G3" "Snapshots ($($snaps.Count))" ($(if ($snapFailures.Count -eq 0) { "PASS" } else { "FAIL" })) `
    ($(if ($snapFailures.Count -eq 0) { "harness/out/snapshots/*.png" } else { $snapFailures -join "; " })) $sw.Elapsed.TotalSeconds

# ---------------- G4 pixel compare ----------------
Write-Step "G4 pixel compare vs reference"
$m = Measure-Block { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "measure-panel.ps1") -Candidate (Join-Path $snapDir "card.png") 2>&1 | Out-String }
$pixelOk = ($LASTEXITCODE -eq 0)
$line = ($m.Result -split "`n" | Where-Object { $_ -match "candidate|RESULT|  - " }) -join " | "
Add-Gate "G4" "Pixel compare (card vs reference)" ($(if ($pixelOk) { "PASS" } else { "FAIL" })) $line.Trim() $m.Seconds

# ---------------- G5 package ----------------
Write-Step "G5 package"
$version = Get-AppVersion
$setup = Join-Path $Root "artifacts\installer\UsageTray-Setup-$version.exe"
if ($SkipPackage) {
    Add-Gate "G5" "Package (publish + installer)" "SKIP" "-SkipPackage" 0
} else {
    $m = Measure-Block { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "package.ps1") 2>&1 | Out-String }
    $pkgOk = ($LASTEXITCODE -eq 0) -and (Test-Path $setup) -and (Test-Path (Get-PublishedExe))
    $detail = if ($pkgOk) { "{0} ({1:N1} MB)" -f (Split-Path $setup -Leaf), ((Get-Item $setup).Length / 1MB) } else { "package.ps1 exit=$LASTEXITCODE" }
    $memOk = $true
    if ($pkgOk) {
        # NFR-04 on the published single-file exe, fixture mode (no API call, own mutex).
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $pub = Get-PublishedExe
        $fx = "`"$fixtures\usage-live-2026-12-03.json`""
        $first = Start-Process -FilePath $pub -ArgumentList @("--background", "--fixture", $fx) -PassThru
        Start-Sleep -Seconds 3
        $bg = Get-WorkingSetMB $first
        # A second launch without --background asks the first instance to show its main window (FR-13).
        $opener = Start-Process -FilePath $pub -ArgumentList @("--fixture", $fx) -PassThru
        [void]$opener.WaitForExit(5000)
        Start-Sleep -Seconds 3
        $main = Get-WorkingSetMB $first
        if (-not $first.HasExited) { Stop-Process -Id $first.Id -Force -ErrorAction SilentlyContinue }
        $sw.Stop()
        $limitMB = 200   # NFR-04 / ADR-008
        $memOk = ($bg -gt 0) -and ($bg -lt $limitMB) -and ($main -gt 0) -and ($main -lt $limitMB)
        $detail += "; working set bg=${bg} MB, main window=${main} MB (limit $limitMB, NFR-04)"
        if ($bg -lt 0 -or $main -lt 0) { $detail += "; app exited early (another fixture instance running?)" }
        $m.Seconds += $sw.Elapsed.TotalSeconds
    }
    Add-Gate "G5" "Package (publish + installer + memory)" ($(if ($pkgOk -and $memOk) { "PASS" } else { "FAIL" })) $detail $m.Seconds
    if (-not $pkgOk) { Write-Host $m.Result }
}

# ---------------- G6 live self-test ----------------
Write-Step "G6 live self-test"
$selftestJson = Join-Path $OutDir "selftest.json"
if ($SkipLive) {
    Add-Gate "G6" "Live self-test" "SKIP" "-SkipLive" 0
} else {
    $testExe = if ((-not $SkipPackage) -and (Test-Path (Get-PublishedExe))) { Get-PublishedExe } else { $exe }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $code = Invoke-App $testExe @("--selftest", "--out", $selftestJson)
    $sw.Stop()
    $status = "?"
    if (Test-Path $selftestJson) { try { $status = (Get-Content $selftestJson -Raw | ConvertFrom-Json).status } catch { } }
    # 2 = not logged in, 3 = token expired: environment, not a product defect.
    $gateStatus = switch ($code) { 0 { "PASS" } 2 { "BLOCKED" } 3 { "BLOCKED" } default { "FAIL" } }
    Add-Gate "G6" "Live self-test" $gateStatus "exit=$code status=$status exe=$(Split-Path $testExe -Leaf) -> harness/out/selftest.json" $sw.Elapsed.TotalSeconds
}

# ---------------- G7 secret scan ----------------
Write-Step "G7 secret scan (NFR-01)"
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$leaks = @()
$scanFiles = Get-ChildItem -Path $OutDir -Recurse -File -Include *.json, *.log, *.txt, *.trx, *.md -ErrorAction SilentlyContinue
$scanFiles += Get-ChildItem -Path (Join-Path $Root "harness\reports") -Recurse -File -ErrorAction SilentlyContinue
# Token VALUES only: a report may name the fields (e.g. "no refreshToken in src/") without leaking anything.
$patterns = @("sk-ant-[A-Za-z0-9_\-]{10,}", "Bearer\s+[A-Za-z0-9_\-\.]{20,}", "(access|refresh)Token""?\s*[:=]\s*""?[A-Za-z0-9_\-\.]{16,}")
# Also look for the real token itself, without ever printing it.
$token = $null
$cred = Join-Path $env:USERPROFILE ".claude\.credentials.json"
if ($env:CLAUDE_CONFIG_DIR) { $cred = Join-Path $env:CLAUDE_CONFIG_DIR ".credentials.json" }
if (Test-Path $cred) {
    try { $token = ((Get-Content $cred -Raw | ConvertFrom-Json).claudeAiOauth.accessToken) } catch { $token = $null }
}
foreach ($f in $scanFiles) {
    $text = Get-Content $f.FullName -Raw -ErrorAction SilentlyContinue
    if (-not $text) { continue }
    foreach ($p in $patterns) { if ($text -match $p) { $leaks += "$($f.Name): pattern '$p'" } }
    if ($token -and $token.Length -gt 20 -and $text.Contains($token)) { $leaks += "$($f.Name): contains the OAuth access token" }
}
$token = $null
$sw.Stop()
Add-Gate "G7" "Secret scan" ($(if ($leaks.Count -eq 0) { "PASS" } else { "FAIL" })) `
    ($(if ($leaks.Count -eq 0) { "$($scanFiles.Count) files clean" } else { $leaks -join "; " })) $sw.Elapsed.TotalSeconds

# ---------------- summary ----------------
$failed = @($gates | Where-Object { $_.status -eq "FAIL" }).Count
$result = [ordered]@{
    version   = $version
    finishedAt = (Get-Date).ToString("o")
    machine   = $env:COMPUTERNAME
    passed    = ($failed -eq 0)
    gates     = $gates
}
$resultFile = Join-Path $OutDir "verify-result.json"
$result | ConvertTo-Json -Depth 5 | Set-Content -Path $resultFile -Encoding UTF8
Write-Host ""
Write-Host ("Verification {0}: {1}" -f ($(if ($failed -eq 0) { "PASSED" } else { "FAILED" })), $resultFile) -ForegroundColor ($(if ($failed -eq 0) { "Green" } else { "Red" }))
exit $(if ($failed -eq 0) { 0 } else { 1 })
