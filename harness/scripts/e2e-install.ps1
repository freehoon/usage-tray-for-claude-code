<#
.SYNOPSIS
  Gate G8: install -> auto-start entry -> run -> single instance -> uninstall, end to end.
.DESCRIPTION
  CHANGES THIS MACHINE: installs the app for the current user, writes the HKCU Run value,
  starts the app (and shows its main window for E9), then uninstalls it (unless -KeepInstalled).
  Ask the user before running.
  If the user already has the app installed, this replaces and then removes it.
  Writes harness/out/e2e-install.json. Exit 0 = all checks passed.
#>
param([switch]$KeepInstalled)
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = "Continue"

$version = Get-AppVersion
$setup = Join-Path $Root "artifacts\installer\UsageTray-Setup-$version.exe"
if (-not (Test-Path $setup)) { Write-Host "Installer missing. Run package.ps1 first." -ForegroundColor Red; exit 2 }

$installDir = Join-Path $env:LOCALAPPDATA "Programs\ClaudeUsageTray"
$exe = Join-Path $installDir "ClaudeUsageTray.exe"
$runKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$checks = New-Object System.Collections.ArrayList
function Check([string]$Id, [string]$Name, [bool]$Ok, [string]$Detail = "") {
    [void]$checks.Add([ordered]@{ id = $Id; name = $Name; ok = $Ok; detail = $Detail })
    Write-Host ("[{0}] {1} {2} {3}" -f ($(if ($Ok) { "PASS" } else { "FAIL" })), $Id, $Name, $Detail) -ForegroundColor ($(if ($Ok) { "Green" } else { "Red" }))
}
function Get-AppProcesses { @(Get-Process -Name "ClaudeUsageTray" -ErrorAction SilentlyContinue) }

Write-Step "Stop running instances"
Get-AppProcesses | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 500

Write-Step "Silent install with auto-start task"
$log = Join-Path $OutDir "install.log"
$p = Start-Process -FilePath $setup -ArgumentList @("/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/TASKS=autostart", "/LOG=`"$log`"") -PassThru -Wait
Check "E1" "Installer exit code 0" ($p.ExitCode -eq 0) "exit=$($p.ExitCode)"
Check "E2" "Exe installed (per-user, no admin)" (Test-Path $exe) $exe
$runValue = (Get-ItemProperty -Path $runKey -Name "ClaudeUsageTray" -ErrorAction SilentlyContinue).ClaudeUsageTray
$expected = "`"$exe`" --background"
Check "E3" "HKCU Run value written" ($runValue -eq $expected) "value=$runValue"
$shortcut = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Usage Tray for Claude Code.lnk"
Check "E4" "Start menu shortcut" (Test-Path $shortcut) $shortcut

Write-Step "Start like Windows sign-in does (--background)"
Start-Process -FilePath $exe -ArgumentList "--background" | Out-Null
Start-Sleep -Seconds 3
$procs = Get-AppProcesses
Check "E5" "App running in background" ($procs.Count -eq 1) "processes=$($procs.Count)"

Write-Step "Second launch must not create a second instance"
$second = Start-Process -FilePath $exe -ArgumentList "--background" -PassThru
$exited = $second.WaitForExit(5000)
Start-Sleep -Milliseconds 500
Check "E6" "Second instance exits by itself" $exited "exit=$(if ($exited) { $second.ExitCode } else { 'still running' })"
Check "E7" "Still exactly one process" ((Get-AppProcesses).Count -eq 1) "processes=$((Get-AppProcesses).Count)"

$limitMB = 200   # NFR-04 / ADR-008
$mem = (Get-AppProcesses | Select-Object -First 1).WorkingSet64 / 1MB
Check "E8" "Working set under $limitMB MB (NFR-04)" ($mem -lt $limitMB) ("{0:N0} MB" -f $mem)

Write-Step "Open the main window in the running instance (NFR-04 with a window shown)"
# A launch without --background asks the running instance to show its main window, then exits.
$opener = Start-Process -FilePath $exe -PassThru
[void]$opener.WaitForExit(5000)
Start-Sleep -Seconds 3
$mem = (Get-AppProcesses | Select-Object -First 1).WorkingSet64 / 1MB
Check "E9" "Working set with main window under $limitMB MB (NFR-04)" ($mem -lt $limitMB) ("{0:N0} MB, processes={1}" -f $mem, (Get-AppProcesses).Count)

if ($KeepInstalled) {
    Write-Host "Keeping the installation (-KeepInstalled)." -ForegroundColor Yellow
} else {
    Write-Step "Silent uninstall"
    $uninstaller = Join-Path $installDir "unins000.exe"
    $u = Start-Process -FilePath $uninstaller -ArgumentList @("/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART") -PassThru -Wait
    Start-Sleep -Seconds 2
    Check "U1" "Uninstaller exit code 0" ($u.ExitCode -eq 0) "exit=$($u.ExitCode)"
    Check "U2" "Process stopped" ((Get-AppProcesses).Count -eq 0) "processes=$((Get-AppProcesses).Count)"
    Check "U3" "Exe removed" (-not (Test-Path $exe))
    $after = (Get-ItemProperty -Path $runKey -Name "ClaudeUsageTray" -ErrorAction SilentlyContinue).ClaudeUsageTray
    Check "U4" "Run value removed" ($null -eq $after) "value=$after"
    Check "U5" "Cache/log folder removed" (-not (Test-Path (Join-Path $env:LOCALAPPDATA "ClaudeUsageTray")))
}

$failed = @($checks | Where-Object { -not $_.ok }).Count
[ordered]@{ version = $version; finishedAt = (Get-Date).ToString("o"); passed = ($failed -eq 0); checks = $checks } |
    ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $OutDir "e2e-install.json") -Encoding UTF8
Write-Host ""
Write-Host ("E2E {0} -> harness/out/e2e-install.json" -f ($(if ($failed -eq 0) { "PASSED" } else { "FAILED ($failed)" })))
exit $(if ($failed -eq 0) { 0 } else { 1 })
