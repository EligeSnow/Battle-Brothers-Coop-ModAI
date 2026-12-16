param([Parameter(Mandatory = $true)][string]$SourceRun, [switch]$Visible, [switch]$TransferGuestSave, [switch]$ProveDamagedGuestIsRejected, [switch]$UseJourneyCheckpoint, [switch]$SelectLatestCheckpoint)
$ErrorActionPreference = 'Stop'

$testRoot = 'C:\Games\Battle Brothers - COOP TEST'
$build = Join-Path $testRoot 'local\coop-campaign-1.5.0.15-build'
$qaRoot = [IO.Path]::GetFullPath((Join-Path $build 'qa-runs') + '\')
$SourceRun = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $SourceRun).ProviderPath)
if (!$SourceRun.StartsWith($qaRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Source is not a disposable BB QA run' }
$from = Get-Content -LiteralPath (Join-Path $SourceRun 'manifest.json') -Raw | ConvertFrom-Json
if ($from.run -ne $SourceRun -or $from.testExe -ne (Join-Path $testRoot 'win32\BattleBrothers.exe')) { throw 'Source QA manifest mismatch' }
$logicalClock = if($from.twoBattles){2}elseif($from.worldPhase){1}else{0}
$stem=if($from.twoBattles){'bbcoop_qa_campaign_result2'}else{'bbcoop_qa_campaign_result'}
if ($from.protectBattleSettlement) {
    & (Join-Path $PSScriptRoot 'verify_campaign_settlement_preflight_qa.ps1') $SourceRun
    if ($from.trackPeerTravel) { & (Join-Path $PSScriptRoot 'verify_campaign_live_travel_qa.ps1') $SourceRun }
} elseif ($from.guestHire) {
    & (Join-Path $PSScriptRoot 'verify_campaign_guest_hire_qa.ps1') $SourceRun
} elseif ($from.trackPeerTravel) {
    & (Join-Path $PSScriptRoot 'verify_campaign_live_travel_qa.ps1') $SourceRun
} elseif ($from.contractCatalog) {
    & (Join-Path $PSScriptRoot 'verify_campaign_contract_catalog_qa.ps1') $SourceRun
} elseif ($from.variableRoster) {
    & (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $SourceRun
} elseif ($from.twoBattles) {
    & (Join-Path $PSScriptRoot 'verify_campaign_two_battles_qa.ps1') $SourceRun
} elseif ($from.nativeLoot) {
    & (Join-Path $PSScriptRoot 'verify_campaign_native_loot_qa.ps1') $SourceRun
} elseif ($from.worldOpponent) {
    & (Join-Path $PSScriptRoot 'verify_campaign_world_opponent_qa.ps1') $SourceRun
} elseif ($from.rangedTurn) {
    & (Join-Path $PSScriptRoot 'verify_campaign_ranged_turn_qa.ps1') $SourceRun
} elseif ($from.gearResult) {
    & (Join-Path $PSScriptRoot 'verify_campaign_gear_result_qa.ps1') $SourceRun
} elseif ($logicalClock -eq 1) {
    & (Join-Path $PSScriptRoot 'verify_campaign_independent_travel_qa.ps1') $SourceRun
} else {
    & (Join-Path $PSScriptRoot 'verify_campaign_result_receipt_qa.ps1') $SourceRun
}
if ($from.postPatrolTravel) {
    & (Join-Path $PSScriptRoot 'verify_campaign_post_patrol_travel_qa.ps1') $SourceRun
} elseif ($from.sharedPatrol) {
    & (Join-Path $PSScriptRoot 'verify_campaign_shared_patrol_qa.ps1') $SourceRun
}
$marketItem=$null
if ($from.guestMarket) {
    $proof=@(& (Join-Path $PSScriptRoot 'verify_campaign_guest_market_qa.ps1') $SourceRun)
    $proof | Write-Output
    $match=@($proof | Where-Object { $_ -is [string] -and $_ -cmatch '^BB_GUEST_MARKET=PASS item=[a-z0-9_.]+ ' })
    if ($match.Count -ne 1 -or $match[0] -cnotmatch '^BB_GUEST_MARKET=PASS item=([a-z0-9_.]+) ') {throw 'Market verification did not identify one exact item class.'}
    $marketItem=$Matches[1]
}
$pairTool=Join-Path $build 'bb-coop-pair-archive-qa.exe'
$pair=Join-Path $SourceRun 'offline-checkpoint\checkpoint-1'
$received=$null; $wireHash=$null
if ($SelectLatestCheckpoint) {
    if ($UseJourneyCheckpoint -or $TransferGuestSave -or $ProveDamagedGuestIsRejected) {
        throw 'Latest-checkpoint recovery selects one existing pair without writing a new archive.'
    }
    $selection=& (Join-Path $PSScriptRoot 'get_bbcoop_latest_checkpoint_qa.ps1') -SourceRun $SourceRun
    $UseJourneyCheckpoint=$selection.journeyCheckpoint
    "BB_QA_LATEST_CHECKPOINT_SELECTED generation=$($selection.generation)"
}
if ($ProveDamagedGuestIsRejected -and !$TransferGuestSave) {throw 'Damage check requires -TransferGuestSave.'}
if ($UseJourneyCheckpoint) {
    if (!$from.journeyCheckpoint -or $from.twoBattles -or $logicalClock -ne 1) {
        throw 'Journey restore requires the dedicated two-checkpoint local fixture.'
    }
    foreach ($role in @('A','B')) {
        $base=Join-Path $SourceRun "$role\profile\Documents\Battle Brothers"
        $local=if($role -eq 'A'){125}else{121}
        $log=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
        $expected="COOP_QA_CAMPAIGN_JOURNEY_SAVED role=party_$role stem=bbcoop_qa_campaign_journey_$role local=$local,-4"
        if ([regex]::Matches($log,$expected).Count -ne 1 -or
            !(Test-Path -LiteralPath (Join-Path $base "savegames\bbcoop_qa_campaign_journey_$role.sav") -PathType Leaf)) {
            throw "$role did not save its separately acknowledged travel position."
        }
    }
    $firstMode=if (Test-Path -LiteralPath $pair) {'verify'}else{'commit'}
    & $pairTool $firstMode $SourceRun "$logicalClock"
    if ($LASTEXITCODE -ne 0) {throw 'Original battle checkpoint could not be verified.'}
    $pair=Join-Path $SourceRun 'offline-checkpoint\checkpoint-2'
    $stem='bbcoop_qa_campaign_journey'
}
if ($TransferGuestSave) {
    if (Test-Path -LiteralPath $pair) {throw 'Network checkpoint QA requires a fresh, unarchived completed run.'}
    $out=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $SourceRun -GuestResult -JourneyGuestResult:$UseJourneyCheckpoint)
    $out | Write-Output
    $paths=@($out | Where-Object { $_ -is [string] -and $_.StartsWith('BB_GUEST_RESULT_RECEIVED=',[StringComparison]::Ordinal) })
    if ($paths.Count -ne 1) {throw 'Expected one authenticated guest save file.'}
    $received=$paths[0].Substring('BB_GUEST_RESULT_RECEIVED='.Length)
    $wireMode=if($UseJourneyCheckpoint){'commit-journey-received'}else{'commit-received'}
    if ($ProveDamagedGuestIsRejected) {
        $damagedDir=Join-Path $build ('bootstrap-transfer-'+[guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $damagedDir | Out-Null
        $damaged=Join-Path $damagedDir 'received-host.sav'
        $bytes=[IO.File]::ReadAllBytes($received)
        if ($bytes.Length -lt 4096) {throw 'Received test file smaller than expected.'}
        $bytes[4095]=$bytes[4095] -bxor 1
        [IO.File]::WriteAllBytes($damaged,$bytes)
        $result=@(& $pairTool $wireMode $SourceRun "$logicalClock" $damaged 2>&1)
        if ($LASTEXITCODE -eq 0 -or ($result -join ' ') -notmatch 'received guest bytes do not match' -or
            (Test-Path -LiteralPath $pair)) {throw 'A damaged guest file was not cleanly refused.'}
        'BB_GUEST_RESULT_DAMAGED_REJECTED'
    }
    $wireHash=(Get-FileHash -LiteralPath $received).Hash
    & $pairTool $wireMode $SourceRun "$logicalClock" $received
    if ($LASTEXITCODE -ne 0) {throw 'Network-delivered guest result did not form an exact pair.'}
} else {
    $pairMode=if ($UseJourneyCheckpoint) {
        if (Test-Path -LiteralPath $pair) {'verify-journey'} else {'commit-journey'}
    } else {
        if (Test-Path -LiteralPath $pair) {'verify'} else {'commit'}
    }
    & $pairTool $pairMode $SourceRun "$logicalClock"
    if ($LASTEXITCODE -ne 0) { throw 'Post-battle pair is incomplete or invalid' }
}
foreach ($role in @('A','B')) {
    $label=if($role -eq 'A'){'host'}else{'guest'}
    $original=Join-Path $SourceRun "$role\profile\Documents\Battle Brothers\savegames\$($stem)_$role.sav"
    if ((Get-FileHash -LiteralPath (Join-Path $pair "$label.sav")).Hash -cne (Get-FileHash -LiteralPath $original).Hash) {
        throw "$role archived save no longer matches the verified scenario"
    }
}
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
$chat = Get-Process ChatGPT | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
if ($null -eq $chat) { throw 'ChatGPT desktop anchor is unavailable' }
& (Join-Path $build 'bb-coop-desktop-check.exe') ([string]$chat.MainWindowHandle)
if ($LASTEXITCODE -ne 0) { throw 'Desktop anchor check failed' }

$runName = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), (Get-Random -Minimum 1000 -Maximum 9999)
$run = Join-Path $build (Join-Path 'qa-runs' $runName)
$secret = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$probe=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0))
try { $port=$probe.Client.LocalEndPoint.Port } finally { $probe.Dispose() }
$seed = 20261206
foreach ($role in @('A', 'B')) {
    $dir = Join-Path $run $role
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $build 'bb-coop-bridge.dll') -Destination (Join-Path $dir 'bb-coop-bridge.dll') -Force
    Copy-Item -LiteralPath (Join-Path $build 'campaign-result-rejoin-mod') -Destination (Join-Path $dir 'mod') -Recurse
    if ($UseJourneyCheckpoint) {
        $menu=Join-Path $dir 'mod\scripts\states\main_menu_state.nut'
        $wire=[IO.File]::ReadAllText($menu)
        $old='"bbcoop_qa_campaign_result_"'
        $next='"bbcoop_qa_campaign_journey_"'
        if ([regex]::Matches($wire,[regex]::Escape($old)).Count -ne 1) {
            throw 'Cannot identify the expected test menu checkpoint kind. Game not started.'
        }
        [IO.File]::WriteAllText($menu,$wire.Replace($old,$next))
    }
    if ($logicalClock -gt 0) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value "this.getroottable().CoopQAColdRestoreLogicalHour <- $logicalClock;" -Encoding utf8 }
    if ($from.sharedPatrol) {
        & (Join-Path $PSScriptRoot 'update_campaign_shared_patrol_cold_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($marketItem) {
        & (Join-Path $PSScriptRoot 'update_campaign_guest_market_cold_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
        $setting='this.getroottable().CoopQAColdMarketGood <- "'+$marketItem+'";'
        Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value $setting -Encoding utf8
    }
    if ($from.expandHostRoster -and $role -eq 'A') {
        $world=Join-Path $dir 'mod\scripts\states\world_state.nut'
        $wire=[IO.File]::ReadAllText($world)
        $before='root.CoopQAColdFourGuest && role == "party_B" ? 4 : 3'
        if (!$wire.Contains($before)) {throw 'Cold test roster seam missing'}
        [IO.File]::WriteAllText($world,$wire.Replace($before,'root.CoopQAColdFourGuest ? 4 : 3'))
    }
    if ($from.variableRoster) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAColdFourGuest <- true;' -Encoding utf8 }
    if ($from.twoBattles) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAColdSeriesResult <- true;' -Encoding utf8 }
    if ($from.nativeLoot -or $from.twoBattles) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAColdVerifyNativeLoot <- true;' -Encoding utf8 }
    if ($from.worldOpponent -or $from.twoBattles) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAColdVerifyWorldOpponentAbsent <- true;' -Encoding utf8 }
    if ($from.gearResult -or $from.twoBattles) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAColdRestoreGear <- true;' -Encoding utf8 }
    $relative = "$role\profile\Documents\Battle Brothers\savegames"
    $label = if ($role -eq 'A') {'host'} else {'guest'}
    $incoming = Join-Path $pair "$label.sav"
    $outdir = Join-Path $run $relative
    New-Item -ItemType Directory -Path $outdir -Force | Out-Null
    $staged = Join-Path $outdir "$($stem)_$role.sav"
    Copy-Item -LiteralPath $incoming -Destination $staged
    if ((Get-FileHash -LiteralPath $incoming).Hash -ne (Get-FileHash -LiteralPath $staged).Hash) {
        throw "$role staged save does not match the verified test profile"
    }
}
@("mode=host", "seed=$seed", "port=$port", "secret=$secret", 'allow_lan=false') |
    Set-Content -LiteralPath (Join-Path $run 'A\coop-session.cfg') -Encoding ascii
@('mode=join', "seed=$seed", "port=$port", 'local_port=0', 'host=127.0.0.1', "secret=$secret") |
    Set-Content -LiteralPath (Join-Path $run 'B\coop-session.cfg') -Encoding ascii

$launcher = Join-Path $build 'bb-coop-launcher.exe'
$started = @()
try {
    foreach ($role in @('A', 'B')) {
        $launchArgs = @($testRoot, (Join-Path $run "$role\bb-coop-bridge.dll"), '--launch', '--anchor-hwnd', [string]$chat.MainWindowHandle)
        if (-not $Visible) { $launchArgs += '--minimized' }
        & $launcher @launchArgs
        if ($LASTEXITCODE -ne 0) { throw "Launcher failed for $role" }
        Start-Sleep -Seconds 2
        $candidates = @(Get-CimInstance Win32_Process -Filter "name='BattleBrothers.exe'" |
            Where-Object { $_.ExecutablePath -eq $testExe -and $_.ProcessId -notin $started })
        if ($candidates.Count -ne 1) { throw "Could not identify the new $role client" }
        $started += [int]$candidates[0].ProcessId
    }
    @{ run = $run; pids = $started; testExe = $testExe; port = $port; seed = $seed; sourceRun = $SourceRun; offlinePair = $pair; journeyCheckpoint = [bool]$UseJourneyCheckpoint; latestCheckpoint = [bool]$SelectLatestCheckpoint; guestWireFile = $received; guestWireHash = $wireHash; logicalClock = $logicalClock } |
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
}
