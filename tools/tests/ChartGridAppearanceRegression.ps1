param([int] $TimeoutSeconds = 120, [string] $Executable = '')
$ErrorActionPreference = 'Stop'
$taskSource = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$taskBin = Join-Path $taskSource 'export/release/windows/bin'
$taskExecutable = if ($Executable) { $Executable } else { Join-Path $taskBin 'LuaSlice.exe' }
if (-not (Test-Path -LiteralPath $taskExecutable)) { throw 'Build the migrated preview binary before running this native test.' }
$taskRuntime = Join-Path $taskSource ('.work/chart-grid/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$taskMod = Join-Path $taskRuntime 'mods/psych-lua-test'
New-Item -ItemType Directory -Path (Join-Path $taskMod 'scripts') -Force | Out-Null
foreach ($taskFolder in @('assets', 'manifest', 'plugins')) {
    $taskTarget = Join-Path $taskBin $taskFolder
    if (Test-Path -LiteralPath $taskTarget) { New-Item -ItemType Junction -Path (Join-Path $taskRuntime $taskFolder) -Target $taskTarget | Out-Null }
}
Get-ChildItem -LiteralPath $taskBin -File | Where-Object { $_.Extension -in @('.dll', '.ndll') } | Copy-Item -Destination $taskRuntime
Copy-Item -LiteralPath $taskExecutable -Destination (Join-Path $taskRuntime 'LuaSlice.exe')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'ChartGridAppearanceRegression.hxc') -Destination (Join-Path $taskMod 'scripts')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/scripts-meta.json') -Destination (Join-Path $taskMod '_polymod_meta.json')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/psych-test.marker') -Destination $taskRuntime
$taskStdout = Join-Path $taskRuntime 'stdout.log'
$taskProcess = Start-Process -WindowStyle Hidden -FilePath (Join-Path $taskRuntime 'LuaSlice.exe') -ArgumentList '--lua-test' -WorkingDirectory $taskRuntime -RedirectStandardOutput $taskStdout -RedirectStandardError (Join-Path $taskRuntime 'stderr.log') -PassThru
try {
    $taskDeadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $taskDeadline) {
        Start-Sleep -Milliseconds 500
        $taskProcess.Refresh()
        $taskOutput = if (Test-Path -LiteralPath $taskStdout) { Get-Content -LiteralPath $taskStdout -Raw } else { '' }
        if ($taskOutput -match 'GRID_APPEARANCE_REGRESSION_FAILED|Fatal Uncaught|Null Object Reference|Could not parse|Error while parsing|Error while executing function') { throw "Chart grid regression failed. Logs: $taskRuntime" }
        if ($taskOutput -match 'GRID_APPEARANCE_REGRESSION_OK: 5') { Write-Output "PASS: five native chart grid appearance regressions. Logs: $taskRuntime"; exit 0 }
        if ($taskProcess.HasExited) { throw "Chart grid regression exited early. Logs: $taskRuntime" }
    }
    throw "Chart grid regression timed out. Logs: $taskRuntime"
} finally {
    $taskProcess.Refresh()
    if (-not $taskProcess.HasExited) { Stop-Process -Id $taskProcess.Id }
}
