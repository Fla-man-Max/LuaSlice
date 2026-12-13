param([Parameter(Mandatory = $true)][string] $Executable, [int] $TimeoutSeconds = 60)
$ErrorActionPreference = 'Stop'
$menuExe = (Resolve-Path -LiteralPath $Executable).Path
$menuBin = Split-Path -Parent $menuExe
$menuRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$menuRuntime = Join-Path $menuRoot ('.work/script-menu/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$menuMod = Join-Path $menuRuntime 'mods/psych-lua-test'
New-Item -ItemType Directory -Path (Join-Path $menuMod 'scripts/menu'), (Join-Path $menuMod 'scripts/luag'), (Join-Path $menuMod 'scripts/states') -Force | Out-Null
foreach ($menuFolder in @('assets', 'manifest', 'plugins')) {
    $menuInput = Join-Path $menuBin $menuFolder
    if (Test-Path -LiteralPath $menuInput -PathType Container) {
        New-Item -ItemType Junction -Path (Join-Path $menuRuntime $menuFolder) -Target $menuInput | Out-Null
    }
}
Get-ChildItem -LiteralPath $menuBin -File | Where-Object { $_.Extension -in @('.dll', '.ndll') } | Copy-Item -Destination $menuRuntime
Copy-Item -LiteralPath $menuExe -Destination $menuRuntime
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'PreviewGameplayFixture-meta.json') -Destination (Join-Path $menuMod '_polymod_meta.json')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/psych-test.marker') -Destination $menuRuntime
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'ScriptMenuRegression.hxc') -Destination (Join-Path $menuMod 'scripts')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/menu-global.luag') -Destination (Join-Path $menuMod 'global.luag')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/menu-helper.luag') -Destination (Join-Path $menuMod 'scripts/luag/menu-helper.luag')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/menu-isolated.lua') -Destination (Join-Path $menuMod 'scripts/menu/menu-isolated.lua')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/menu-class.lua') -Destination (Join-Path $menuMod 'scripts/states/MainMenuState.lua')
$menuStdout = Join-Path $menuRuntime 'stdout.log'
$menuProcess = Start-Process -WindowStyle Hidden -FilePath (Join-Path $menuRuntime (Split-Path -Leaf $menuExe)) -ArgumentList '--lua-test', '--lua-song=tutorial' -WorkingDirectory $menuRuntime -RedirectStandardOutput $menuStdout -RedirectStandardError (Join-Path $menuRuntime 'stderr.log') -PassThru
try {
    $menuDeadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $menuDeadline) {
        Start-Sleep -Milliseconds 250
        $menuProcess.Refresh()
        $menuOutput = if (Test-Path -LiteralPath $menuStdout) { Get-Content -LiteralPath $menuStdout -Raw } else { '' }
        if ($menuOutput -match 'SCRIPT_MENU_REGRESSION_FAILED|Fatal Uncaught|Error while executing function|LuaScriptManager.*(Error in|Failed to load|Failed to run)') {
            throw "FAILED: original Lua menu lifecycle regression. Logs: $menuRuntime"
        }
        if ($menuOutput -match 'SCRIPT_MENU_REGRESSION_OK' -and $menuOutput -match 'SCRIPT_MENU_GLOBAL_HOOKS_OK' -and $menuOutput -match 'SCRIPT_MENU_ISOLATED_HOOKS_OK' -and $menuOutput -match 'SCRIPT_MENU_CLASS_HOOKS_OK') {
            Write-Output "PASSED: original Lua shared/isolated menu discovery and lifecycle. Logs: $menuRuntime"
            exit 0
        }
        if ($menuProcess.HasExited) { throw "FAILED: fixture exited before completing. Logs: $menuRuntime" }
    }
    throw "FAILED: original Lua menu lifecycle regression timed out. Logs: $menuRuntime"
} finally {
    $menuProcess.Refresh()
    if (-not $menuProcess.HasExited) { Stop-Process -Id $menuProcess.Id }
}
