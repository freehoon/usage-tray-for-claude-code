# Shared helpers for harness scripts. Dot-source: . "$PSScriptRoot\common.ps1"
# Keep this file ASCII-only (Windows PowerShell 5.1 reads BOM-less files as ANSI).

$ErrorActionPreference = "Stop"
$script:Root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$script:OutDir = Join-Path $script:Root "harness\out"
$env:DOTNET_CLI_TELEMETRY_OPTOUT = "1"
$env:DOTNET_NOLOGO = "1"
# English tool output so scripts can parse it on any Windows display language.
$env:DOTNET_CLI_UI_LANGUAGE = "en"
$env:VSLANG = "1033"

function Get-Dotnet {
    $cmd = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $default = "C:\Program Files\dotnet\dotnet.exe"
    if (Test-Path $default) { return $default }
    throw "dotnet SDK not found. Install with: winget install Microsoft.DotNet.SDK.10 --source winget"
}

function Get-Iscc {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe"),
        (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe")
    )
    foreach ($c in $candidates) { if ($c -and (Test-Path $c)) { return $c } }
    throw "Inno Setup 6 (ISCC.exe) not found. Install with: winget install JRSoftware.InnoSetup --source winget --scope user"
}

function Get-AppVersion {
    [xml]$props = Get-Content (Join-Path $script:Root "Directory.Build.props")
    return ($props.Project.PropertyGroup | Where-Object { $_.Version } | Select-Object -First 1).Version
}

function Get-DebugExe { Join-Path $script:Root "src\ClaudeUsageTray\bin\Debug\net10.0-windows\ClaudeUsageTray.exe" }
function Get-ReleaseExe { Join-Path $script:Root "src\ClaudeUsageTray\bin\Release\net10.0-windows\ClaudeUsageTray.exe" }
function Get-PublishedExe { Join-Path $script:Root "artifacts\publish\ClaudeUsageTray.exe" }

# Runs the WinExe and waits; returns the exit code. Arguments are quoted individually.
function Invoke-App([string]$Exe, [string[]]$Arguments) {
    $quoted = $Arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } elseif ($_ -match '[\\:]') { '"' + $_ + '"' } else { $_ } }
    $p = Start-Process -FilePath $Exe -ArgumentList $quoted -PassThru -Wait
    return $p.ExitCode
}

function Write-Step([string]$Text) { Write-Host ""; Write-Host "==> $Text" -ForegroundColor Cyan }
