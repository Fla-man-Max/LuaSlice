param([string] $Haxe = 'haxe')
$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$taskCases = @(
    @{ Name = 'Legacy assets'; Arguments = @('tools/tests/LegacyAssetFileSystemTest.hxml') },
    @{ Name = 'Script discovery'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ScriptDiscoveryTest', '--interp') },
    @{ Name = 'Modchart engine'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ModchartTest', '--interp') },
    @{ Name = 'Empty system locale'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'LocaleGuardMacroTest', '--interp') },
    @{ Name = 'Psych discovery'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'PsychDiscoveryTest', '--interp') },
    @{ Name = 'Alternate script discovery'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'AlternateScriptDiscoveryTest', '--interp') },
    @{ Name = 'Touch gestures'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ChartTouchGestureTest', '--interp') },
    @{ Name = 'Chart vocal selection'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ChartVocalSelectionTest', '--interp') },
    @{ Name = 'Confined new-file paths'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ConfinedPathTest', '--interp') },
    @{ Name = 'Mod selection'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ModSelectionTest', '--interp') },
    @{ Name = 'Mod warnings'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-main', 'ModWarningPolicyTest', '--interp') },
    @{ Name = 'Metadata repair'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-lib', 'polymod', '-lib', 'thx.semver', '-lib', 'jsonpatch', '-lib', 'jsonpath', '-main', 'ModMetadataRepairTest', '--interp') },
    @{ Name = 'Script loader ownership'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-lib', 'polymod', '-lib', 'thx.semver', '-lib', 'jsonpatch', '-lib', 'jsonpath', '-main', 'ScriptClassPolicyTest', '--interp') },
    @{ Name = 'Script properties'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-lib', 'SScript', '-main', 'ScriptPropertiesTest', '--interp') },
    @{ Name = 'NxScript'; Arguments = @('-cp', 'source', '-cp', 'tools/tests', '-lib', 'nxscript', '-main', 'NxInterpreterTest', '--interp') }
)
Push-Location $taskRoot
try {
    foreach ($taskCase in $taskCases) {
        Write-Output ('Running ' + $taskCase.Name)
        $taskArguments = $taskCase.Arguments
        & $Haxe @taskArguments
        if ($LASTEXITCODE -ne 0) { throw ($taskCase.Name + ' failed with exit code ' + $LASTEXITCODE) }
    }
    & (Join-Path $PSScriptRoot 'BuildMenuTest.ps1')
    Write-Output 'Source regression suites passed. Native gameplay and device tests are separate.'
} finally {
    Pop-Location
}
