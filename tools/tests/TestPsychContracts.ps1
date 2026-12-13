param([string] $Executable = '', [int] $TimeoutSeconds = 90, [string] $FixtureScript = '')
$ErrorActionPreference = 'Stop'
$taskWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
$taskPlatform = if ($taskWindows) { 'windows' } else { 'linux' }
$taskName = if ($taskWindows) { 'LuaSlice.exe' } else { 'LuaSlice' }
$taskLinkType = if ($taskWindows) { 'Junction' } else { 'SymbolicLink' }
$taskRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if (-not $Executable) { $Executable = Join-Path $taskRoot "export/release/$taskPlatform/bin/$taskName" }
$taskExecutable = (Resolve-Path -LiteralPath $Executable).Path
$taskBin = Split-Path -Parent $taskExecutable
$taskRuntime = Join-Path $taskRoot ('.work/psych-contracts/' + [Guid]::NewGuid().ToString('N'))
$taskMod = Join-Path $taskRuntime 'mods/psych-lua-test'
New-Item -ItemType Directory -Path (Join-Path $taskMod 'scripts'), (Join-Path $taskMod 'extra') -Force | Out-Null
foreach ($taskName in @('assets', 'manifest', 'plugins')) {
    $taskTarget = Join-Path $taskBin $taskName
    if (Test-Path -LiteralPath $taskTarget) { New-Item -ItemType $taskLinkType -Path (Join-Path $taskRuntime $taskName) -Target $taskTarget | Out-Null }
}
Get-ChildItem -LiteralPath $taskBin -File | Where-Object { $_.Extension -in @('.dll', '.ndll', '.so') -or $_.Name -match '\.so\.' } | Copy-Item -Destination $taskRuntime
Copy-Item -LiteralPath $taskExecutable -Destination (Join-Path $taskRuntime (Split-Path -Leaf $taskExecutable))
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/scripts-meta.json') -Destination (Join-Path $taskMod '_polymod_meta.json')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/psych-test.marker') -Destination $taskRuntime
Copy-Item -LiteralPath $(if ($FixtureScript) { $FixtureScript } else { Join-Path $PSScriptRoot 'psych-lua/api-contract.luap' }) -Destination (Join-Path $taskMod 'scripts/api-contract.luap')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/late-contract.luap') -Destination (Join-Path $taskMod 'extra')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'psych-lua/note-contract.hx') -Destination (Join-Path $taskMod 'extra')
$taskOutput = Join-Path $taskRuntime 'stdout.log'
$taskWindowOptions = @{}
if ($taskWindows) { $taskWindowOptions.WindowStyle = 'Hidden' }
$taskProcess = Start-Process @taskWindowOptions -FilePath (Join-Path $taskRuntime (Split-Path -Leaf $taskExecutable)) -ArgumentList '--lua-test', '--lua-song=tutorial' -WorkingDirectory $taskRuntime -RedirectStandardOutput $taskOutput -RedirectStandardError (Join-Path $taskRuntime 'stderr.log') -PassThru
try {
    $taskDeadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $taskDeadline) {
        Start-Sleep -Milliseconds 500
        $taskProcess.Refresh()
        $taskLog = if (Test-Path $taskOutput) { Get-Content -LiteralPath $taskOutput -Raw } else { '' }
        if ($taskLog -match 'Fatal Uncaught|Null Object Reference|Could not parse superclass|Error while executing function|\[Psych Lua\].*(CALLBACK ERROR|\[onCreatePost\]|\[onCreate\]|\[HScript\])') {
            $taskLog -split '\r?\n' | Where-Object { $_ -match 'Psych Lua|exception|ERROR' } | Select-Object -Last 12
            throw "Psych API contract failed. Logs: $taskRuntime"
        }
        if ($taskLog -match 'PSYCH_API_CONTRACT_OK') { Write-Output "PASS: native Psych API contracts. Logs: $taskRuntime"; exit 0 }
        if ($taskProcess.HasExited) { throw "Psych contract fixture exited early. Logs: $taskRuntime" }
    }
    throw "Psych contract fixture timed out. Logs: $taskRuntime"
} finally {
    $taskProcess.Refresh()
    if (-not $taskProcess.HasExited) { Stop-Process -Id $taskProcess.Id }
}
