<#
.SYNOPSIS  Runs unit tests (gate G2). Results: harness/out/test-results/*.trx
#>
param([ValidateSet("Debug", "Release")] [string]$Configuration = "Release")
. "$PSScriptRoot\common.ps1"

$dotnet = Get-Dotnet
$results = Join-Path $OutDir "test-results"
Write-Step "dotnet test ($Configuration)"
& $dotnet test (Join-Path $Root "tests\ClaudeUsageTray.Core.Tests\ClaudeUsageTray.Core.Tests.csproj") -c $Configuration --nologo `
    --logger "trx;LogFileName=core-tests.trx" --results-directory $results
exit $LASTEXITCODE
