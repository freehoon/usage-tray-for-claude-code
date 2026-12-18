<#
.SYNOPSIS  Builds the solution (gate G1). Exit code = dotnet's.
#>
param([ValidateSet("Debug", "Release")] [string]$Configuration = "Release")
. "$PSScriptRoot\common.ps1"

$dotnet = Get-Dotnet
Write-Step "dotnet build ($Configuration)"
& $dotnet build (Join-Path $Root "ClaudeUsageTray.sln") -c $Configuration --nologo
exit $LASTEXITCODE
