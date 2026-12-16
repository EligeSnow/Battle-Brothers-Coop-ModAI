param([switch]$Visible,[ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd)
$ErrorActionPreference = 'Stop'

$testRoot = (& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$build = Join-Path $testRoot 'local\coop-campaign-1.5.0.15-build'
$testExe = Join-Path $testRoot 'win32\BattleBrothers.exe'
$originalExe = 'C:\Games\Battle Brothers\win32\BattleBrothers.exe'
$expectedOriginalHash = '9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53'

if ((Get-FileHash -LiteralPath $testExe -Algorithm SHA256).Hash -ne $expectedOriginalHash) {
    throw 'Isolated test executable does not match the GOG 1.5.0.15 baseline'
}
if (Test-Path -LiteralPath $originalExe) {
    if ((Get-FileHash -LiteralPath $originalExe -Algorithm SHA256).Hash -ne $expectedOriginalHash) {
        throw 'Original game executable hash changed'
    }
} else {
    Write-Output 'ORIGINAL_INSTALL_ABSENT; testing only the verified isolated copy'
}
if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) {
    throw 'A BattleBrothers process is already running; refusing test launch'
}
if (!$AnchorHwnd) {
    $chat=Get-Process ChatGPT | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
    if (!$chat) {throw 'Open the co-op lobby before preparing a world.'}
    $AnchorHwnd=[string]$chat.MainWindowHandle
}
& (Join-Path $build 'bb-coop-desktop-check.exe') $AnchorHwnd
if ($LASTEXITCODE -ne 0) { throw 'Desktop anchor check failed' }

$runName = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), (Get-Random -Minimum 1000 -Maximum 9999)
$run = Join-Path $build (Join-Path 'qa-runs' $runName)
$secret = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$port = Get-Random -Minimum 30000 -Maximum 50000
$seed = 20261206
foreach ($role in @('A', 'B')) {
    $dir = Join-Path $run $role
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $build 'bb-coop-bridge.dll') -Destination (Join-Path $dir 'bb-coop-bridge.dll') -Force
    & (Join-Path $PSScriptRoot 'copy_bbcoop_runtime_scripts_qa.ps1') (Join-Path $build 'campaign-save-roundtrip-mod') (Join-Path $dir 'mod')
}
@("mode=host", "seed=$seed", "port=$port", 'secret_env=BBCOOP_SESSION_KEY', 'allow_lan=false') |
    Set-Content -LiteralPath (Join-Path $run 'A\coop-session.cfg') -Encoding ascii
@('mode=join', "seed=$seed", "port=$port", 'local_port=0', 'host=127.0.0.1', 'secret_env=BBCOOP_SESSION_KEY') |
    Set-Content -LiteralPath (Join-Path $run 'B\coop-session.cfg') -Encoding ascii

$launcher = Join-Path $build 'bb-coop-launcher.exe'
$started = @()
$previousSecret=$env:BBCOOP_SESSION_KEY
try {
    $env:BBCOOP_SESSION_KEY=$secret
    foreach ($role in @('A', 'B')) {
        $launchArgs = @($testRoot, (Join-Path $run "$role\bb-coop-bridge.dll"), '--launch', '--anchor-hwnd', $AnchorHwnd)
        if (-not $Visible) { $launchArgs += '--minimized' }
        & $launcher @launchArgs
        if ($LASTEXITCODE -ne 0) { throw "Launcher failed for $role" }
        $dll=Join-Path $run "$role\bb-coop-bridge.dll"
        $candidates=@()
        for($i=0;$i -lt 60 -and $candidates.Count -eq 0;$i++){
            $candidates=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue | Where-Object {
                $_.Path -ceq $testExe -and $_.Id -notin $started -and
                    @($_.Modules|Where-Object FileName -CEq $dll).Count -eq 1
            })
            if($candidates.Count -eq 0){Start-Sleep -Milliseconds 250}
        }
        if($candidates.Count -ne 1){throw "Could not identify only the isolated $role client"}
        $started+=[int]$candidates[0].Id
    }
    @{ run = $run; pids = $started; testExe = $testExe; port = $port; seed = $seed } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run 'manifest.json') -Encoding utf8
    Write-Output "QA_RUN=$run"
    Write-Output "QA_PIDS=$($started -join ',')"
} catch {
    foreach ($id in $started) {
        $process = Get-Process -Id $id -ErrorAction SilentlyContinue
        if ($process -and $process.Path -eq $testExe) {
            $null = $process.CloseMainWindow()
        }
    }
    throw
} finally {
    if($null -eq $previousSecret){Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_SESSION_KEY=$previousSecret}
}
