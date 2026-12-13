param([string] $ReferenceExecutable = '', [ValidateSet('ReloadGameRegression', 'LuaSubStateRegression', 'PathGuessRegression', 'FontAssetRegression', 'PsychCallbackCleanupRegression', 'ChartAudioReplacementRegression', 'ChartNoteParamsRegression', 'ChartSnapBoundsRegression', 'ChartVocalFallbackRegression', 'ChartNoteMoveRegression', 'ChartEditorShortcutsRegression', 'ChartGridAppearanceRegression', 'ChartShortcutClipboardRegression', 'ConfinedWindowsRegression', 'LuaOptionsRegression')][string] $Fixture = 'ReloadGameRegression', [string] $Executable = '')
$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$taskWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
$taskPlatform = if ($taskWindows) { 'windows' } else { 'linux' }
$taskExecutableName = if ($taskWindows) { 'LuaSlice.exe' } else { 'LuaSlice' }
$taskBin = if ($Executable) { Split-Path -Parent (Resolve-Path -LiteralPath $Executable).Path } else { Join-Path $taskRoot "export/release/$taskPlatform/bin" }
$taskLinkType = if ($taskWindows) { 'Junction' } else { 'SymbolicLink' }
$taskRuntime = Join-Path $taskRoot ('.work/reload-game-regression-' + [Guid]::NewGuid().ToString('N'))
$taskMod = Join-Path $taskRuntime 'mods/psych-lua-test'
New-Item -ItemType Directory -Path (Join-Path $taskMod 'scripts') -Force | Out-Null
foreach ($taskName in @('assets', 'manifest', 'plugins')) {
    $taskTarget = Join-Path $taskBin $taskName
    if (Test-Path -LiteralPath $taskTarget) { New-Item -ItemType $taskLinkType -Path (Join-Path $taskRuntime $taskName) -Target $taskTarget | Out-Null }
}
Get-ChildItem -LiteralPath $taskBin -File | Where-Object { $_.Extension -in @('.dll', '.ndll', '.so') -or $_.Name -match '\.so\.' -or $_.Name -eq $taskExecutableName } | Copy-Item -Destination $taskRuntime
if ($Executable) { Copy-Item -LiteralPath $Executable -Destination (Join-Path $taskRuntime $taskExecutableName) -Force }
if ($ReferenceExecutable) { Copy-Item -LiteralPath $ReferenceExecutable -Destination (Join-Path $taskRuntime $taskExecutableName) -Force }
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/scripts-meta.json') -Destination (Join-Path $taskMod '_polymod_meta.json')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/psych-test.marker') -Destination $taskRuntime
Copy-Item -LiteralPath (Join-Path $PSScriptRoot ($Fixture + '.hxc')) -Destination (Join-Path $taskMod 'scripts')
$taskGameArguments = @('--lua-test')
if ($Fixture -eq 'LuaOptionsRegression') {
    New-Item -ItemType Directory -Path (Join-Path $taskMod 'scripts/options') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/options.lua') -Destination (Join-Path $taskMod 'scripts/options/options.lua')
}
if ($Fixture -eq 'ConfinedWindowsRegression') {
    if (-not $taskWindows) { throw 'This fixture requires native Windows junctions.' }
    $taskOutside = New-Item -ItemType Directory -Path ($taskRuntime + '-outside')
    Set-Content -LiteralPath (Join-Path $taskOutside.FullName 'outside.txt') -Value 'outside-marker' -NoNewline
    New-Item -ItemType Junction -Path (Join-Path $taskMod 'external') -Target $taskOutside.FullName | Out-Null
    if ((Get-Content -LiteralPath (Join-Path $taskMod 'external/outside.txt') -Raw) -ne 'outside-marker') { throw 'Invalid junction fixture' }
}
if ($Fixture -eq 'PsychCallbackCleanupRegression') {
    New-Item -ItemType Directory -Path (Join-Path $taskMod 'extra') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/callback-owner.txt') -Destination (Join-Path $taskMod 'extra')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/callback-replacement.txt') -Destination (Join-Path $taskMod 'extra')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/callback-control.luap') -Destination (Join-Path $taskMod 'scripts/control.luap')
    $taskGameArguments += '--lua-song=tutorial'
}
if ($Fixture -eq 'LuaSubStateRegression') {
    New-Item -ItemType Directory -Path (Join-Path $taskMod 'scripts/states') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'original-lua/substate.lua') -Destination (Join-Path $taskMod 'scripts/states/MusicBeatSubState.lua')
}
if ($Fixture -eq 'PathGuessRegression') {
    New-Item -ItemType Directory -Path (Join-Path $taskMod 'images') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $taskBin 'assets/ui/back-button.png') -Destination (Join-Path $taskMod 'images/luaslice-path-guess.png')
}
$taskOut = Join-Path $taskRuntime 'stdout.log'
$taskWindowOptions = @{}
if ($taskWindows) { $taskWindowOptions.WindowStyle = 'Hidden' }
$taskProcess = Start-Process @taskWindowOptions -FilePath (Join-Path $taskRuntime $taskExecutableName) -ArgumentList $taskGameArguments -WorkingDirectory $taskRuntime -RedirectStandardOutput $taskOut -RedirectStandardError (Join-Path $taskRuntime 'stderr.log') -PassThru
try {
    $taskDeadline = (Get-Date).AddSeconds(180)
    while ((Get-Date) -lt $taskDeadline) {
        Start-Sleep -Milliseconds 500
        $taskProcess.Refresh()
        $taskLog = Get-Content -LiteralPath $taskOut -Raw
        if ($taskLog -match ('Error while (executing|parsing) function ' + [regex]::Escape($Fixture)) -or $taskLog -match 'Fatal Uncaught|Could not parse superclass|Hot reload step.*failed|Loading failed:|LuaScriptManager.*Error in') {
            $taskLog -split '\r?\n' | Select-Object -Last 18
            throw "$Fixture failed. Logs: $taskRuntime"
        }
        if ($Fixture -eq 'PsychCallbackCleanupRegression' -and $taskLog -match 'PSYCH_CALLBACK_CLEANUP_OK') {
            Write-Output "PASS: unloaded HScript callbacks are removed and native callbacks restored. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartAudioReplacementRegression' -and $taskLog -match 'CHART_AUDIO_REPLACEMENT_OK') {
            Write-Output "PASS: chart replacement releases the old instrumental and preserves shared audio bytes. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartNoteParamsRegression' -and $taskLog -match 'CHART_NOTE_PARAMS_OK') {
            Write-Output "PASS: typed note parameter controls, named values, sparse notes, undo/redo and serialization. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartSnapBoundsRegression' -and $taskLog -match 'CHART_SNAP_BOUNDS_OK') {
            Write-Output "PASS: snapping bounds, invalid saved preferences and normal preference saving. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartVocalFallbackRegression' -and $taskLog -match 'CHART_VOCAL_FALLBACK_OK') {
            Write-Output "PASS: combined vocal fallback, variations and modern track preference. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartNoteMoveRegression' -and $taskLog -match 'CHART_NOTE_MOVE_OK') {
            Write-Output "PASS: note/event move, undo/redo and paste selection integrity. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartShortcutClipboardRegression' -and $taskLog -match 'CHART_SHORTCUT_CLIPBOARD_OK') {
            Write-Output "PASS: note-only Shortcuts clipboard scope. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ConfinedWindowsRegression' -and $taskLog -match 'CONFINED_WINDOWS_OK') {
            Write-Output "PASS: script file lookup rejects an outside Windows junction. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'LuaOptionsRegression' -and $taskLog -match 'LUA_OPTIONS_NATIVE_OK') {
            Write-Output "PASS: actual Lua Options page, native controls, navigation and two successive saved writes. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartEditorShortcutsRegression' -and $taskLog -match 'CHART_EDITOR_SHORTCUTS_OK') {
            Write-Output "PASS: single-window Shortcuts pages, native event insertion and undo. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'ChartGridAppearanceRegression' -and $taskLog -match 'GRID_APPEARANCE_REGRESSION_OK: 5') {
            Write-Output "PASS: five native grid appearance and persistence cases. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'FontAssetRegression' -and $taskLog -match 'FONT_ASSET_REGRESSION_OK') {
            Write-Output "PASS: embedded fonts load through the native asset cache. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'PathGuessRegression' -and $taskLog -match 'PATH_GUESS_REGRESSION_OK') {
            Write-Output "PASS: runtime guesses stay separate from declared compatibility aliases. Logs: $taskRuntime"
            exit 0
        }
        if ($Fixture -eq 'LuaSubStateRegression' -and $taskLog -match 'LUA_SUBSTATE_REGRESSION_OK' -and $taskLog -match 'LUA_SUBSTATE_LIFECYCLE_OK') {
            Write-Output "PASS: original Lua substate lifecycle, state properties and object ownership. Logs: $taskRuntime"
            exit 0
        }
        if ($taskLog -match 'RELOAD_GAME_REGRESSION_OK' -and $taskLog -match 'RELOAD_GAME_DUPLICATE_GUARD_OK') {
            Write-Output "PASS: Reload Game duplicate lock, debug integration, and unsaved chart round trip. Logs: $taskRuntime"
            exit 0
        }
        if ($taskProcess.HasExited) { break }
    }
    throw "$Fixture did not complete. Logs: $taskRuntime"
} finally {
    $taskProcess.Refresh()
    if (-not $taskProcess.HasExited) { Stop-Process -Id $taskProcess.Id }
}
