<#
.SYNOPSIS
  Publishes a self-contained single-file exe and builds the Inno Setup installer (gate G5).
.OUTPUTS
  artifacts\publish\ClaudeUsageTray.exe
  artifacts\installer\UsageTray-Setup-<version>.exe
#>
param([switch]$SkipInstaller)
. "$PSScriptRoot\common.ps1"

$dotnet = Get-Dotnet
$version = Get-AppVersion
$publishDir = Join-Path $Root "artifacts\publish"

Write-Step "dotnet publish v$version (win-x64, self-contained, single file, uncompressed)"
# No EnableCompressionInSingleFile: a compressed bundle inflates every assembly into private
# memory (+130 MB working set, NFR-04 / ADR-005). Inno Setup compresses the installer anyway.
& $dotnet publish (Join-Path $Root "src\ClaudeUsageTray\ClaudeUsageTray.csproj") -c Release -r win-x64 --self-contained true `
    -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=false `
    -p:DebugType=none -o $publishDir --nologo
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$exe = Join-Path $publishDir "ClaudeUsageTray.exe"
Write-Host ("published: {0} ({1:N1} MB)" -f $exe, ((Get-Item $exe).Length / 1MB))

if ($SkipInstaller) { exit 0 }

$iscc = Get-Iscc
Write-Step "Inno Setup"
& $iscc "/DMyAppVersion=$version" "/DPublishDir=$publishDir" (Join-Path $Root "installer\ClaudeUsageTray.iss")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$setup = Join-Path $Root "artifacts\installer\UsageTray-Setup-$version.exe"
Write-Host ("installer: {0} ({1:N1} MB)" -f $setup, ((Get-Item $setup).Length / 1MB))
exit 0
