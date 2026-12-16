param([Parameter(Mandatory = $true)][string]$SourceRun, [Parameter(Mandatory = $true)][string]$ReceivedHostImage, [switch]$Visible, [switch]$ManualAttack, [switch]$RejectReceipt, [switch]$VitalsProjection, [switch]$StarterKit, [switch]$ResultHealth, [switch]$GuestFinish, [switch]$HostStep, [switch]$MoveReceipt, [switch]$RejectMoveReceipt, [switch]$WorldTravel, [switch]$WorldReady, [switch]$RejectWorldReady, [switch]$TwoStrikes, [switch]$WorldPhase, [switch]$EnemyTurn, [switch]$GearState, [switch]$GearResult, [switch]$RangedTurn, [switch]$WorldOpponent, [switch]$RejectOpponentSource, [switch]$NativeLoot, [switch]$PeerWatch, [switch]$HoldAfterOpening, [switch]$NativeTerrain, [switch]$TwoBattles, [switch]$OpponentOffer, [switch]$DeclineOffer, [switch]$FlexibleMove, [switch]$AlternateMove, [switch]$BothMove, [switch]$VariableRoster, [switch]$GuestHire, [switch]$HostDeclinesOffer, [switch]$TrackPeerTravel, [switch]$ExpandHostRoster, [switch]$ProtectBattleSettlement, [switch]$RejectHostSettlement, [switch]$GuestMarket, [switch]$ExtendedTravel, [switch]$ContractCatalog, [switch]$ContractCatalogUI, [switch]$ContractRefresh, [switch]$ContractPreview, [switch]$ContractPreviewUI, [switch]$ContractPreviewDetails, [switch]$SharedPatrol, [switch]$PostPatrolTravel, [switch]$JourneyCheckpoint, [switch]$AgreeJourneyCheckpoint, [switch]$RejectJourneyAgreement, [switch]$ContractVote, [switch]$DeclineContractVote, [switch]$GuestDeclinesContractVote, [switch]$ContractNegotiationPrereq,[switch]$CoopMenuDemo,[switch]$CoopMenuAutoPress,[switch]$FreeMapDemo,[switch]$FreeMapAutoRoute,[switch]$FreeMapProbeAfterLoss)
$ErrorActionPreference = 'Stop'
if ($CoopMenuAutoPress -and !$CoopMenuDemo) {throw 'Automatic menu tests require an explicit isolated menu scenario.'}
if (($FreeMapAutoRoute -or $FreeMapProbeAfterLoss) -and !$FreeMapDemo) {throw 'Automatic free-map input is available only in the isolated demo.'}
if ($FreeMapDemo) {
    if ($SharedPatrol -or $PostPatrolTravel -or $JourneyCheckpoint -or $AgreeJourneyCheckpoint -or
        $RejectJourneyAgreement -or $ContractVote -or $DeclineContractVote -or $GuestDeclinesContractVote -or
        $ContractNegotiationPrereq) {throw 'Free map and scripted gameplay scenarios cannot run together.'}
    $VariableRoster=$true
    $PeerWatch=$true
}
if ($ExtendedTravel) { $TrackPeerTravel=$true }
if ($AgreeJourneyCheckpoint -or $RejectJourneyAgreement) { $JourneyCheckpoint=$true }
if ($JourneyCheckpoint) { $PostPatrolTravel=$true }
if ($PostPatrolTravel) { $SharedPatrol=$true; $ProtectBattleSettlement=$true }
if ($DeclineContractVote -and $GuestDeclinesContractVote) {throw 'Choose one contract refusal role.'}
if ($DeclineContractVote -or $GuestDeclinesContractVote -or $ContractNegotiationPrereq) { $ContractVote=$true }
if ($ContractVote) { $ContractPreviewDetails=$true }
if ($ContractPreviewDetails) { $ContractPreviewUI=$true }
if ($ContractPreviewUI) { $ContractPreview=$true; $ContractCatalogUI=$true }
if ($ContractPreview) { $ContractRefresh=$true }
if ($ContractCatalogUI -or $ContractRefresh) { $ContractCatalog=$true }

if ($GuestHire -or $TrackPeerTravel -or $ExpandHostRoster -or $ProtectBattleSettlement -or $RejectHostSettlement -or $GuestMarket -or $ContractCatalog -or $SharedPatrol) { $VariableRoster=$true }
if ($HostDeclinesOffer) { $OpponentOffer=$true }

$testRoot = 'C:\Games\Battle Brothers - COOP TEST'
$build = Join-Path $testRoot 'local\coop-campaign-1.5.0.15-build'
$qaRoot = [IO.Path]::GetFullPath((Join-Path $build 'qa-runs') + '\')
$SourceRun = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $SourceRun).ProviderPath)
if (!$SourceRun.StartsWith($qaRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Source is not a disposable BB QA run' }
$from = Get-Content -LiteralPath (Join-Path $SourceRun 'manifest.json') -Raw | ConvertFrom-Json
if ($from.run -ne $SourceRun -or $from.testExe -ne (Join-Path $testRoot 'win32\BattleBrothers.exe')) { throw 'Source QA manifest mismatch' }
& (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $SourceRun
$ReceivedHostImage=(Resolve-Path -LiteralPath $ReceivedHostImage).ProviderPath
$receivedDir=Split-Path -Parent $ReceivedHostImage
if ((Split-Path -Parent $receivedDir) -ne $build -or
    (Split-Path -Leaf $receivedDir) -notlike 'bootstrap-transfer-*' -or
    (Split-Path -Leaf $ReceivedHostImage) -ne 'received-host.sav') {
    throw 'Image is not a verified isolated Battle Brothers transfer'
}
$expectedHostImage=Join-Path $SourceRun 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
$expectedImageHash=(Get-FileHash -LiteralPath $expectedHostImage).Hash
$receipt=Get-Content -LiteralPath (Join-Path $receivedDir 'receiver.log') -Raw
if ((Get-FileHash -LiteralPath $ReceivedHostImage).Hash -ne $expectedImageHash -or
    $receipt -notmatch "BOOTSTRAP_VERIFIED[^\r\n]+SHA256=$expectedImageHash") {
    throw 'Received image does not match the reviewed local host bootstrap transfer'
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
    $overlay=if($VariableRoster){"campaign-variable-roster-mod"}elseif($BothMove){"campaign-both-move-mod"}elseif($FlexibleMove -or $AlternateMove){"campaign-flex-move-mod"}elseif($OpponentOffer -or $DeclineOffer){"campaign-encounter-offer-mod"}elseif($TwoBattles){"campaign-two-battles-mod"}elseif($NativeTerrain){"campaign-native-terrain-mod"}elseif($PeerWatch -or $HoldAfterOpening){"campaign-peer-watch-mod"}elseif($NativeLoot){"campaign-native-loot-mod"}elseif($WorldOpponent -or $RejectOpponentSource){"campaign-world-opponent-mod"}elseif($RangedTurn){"campaign-ranged-turn-mod"}elseif($GearResult){"campaign-gear-result-mod"}elseif($GearState){"campaign-gear-state-mod"}elseif($EnemyTurn){"campaign-enemy-turn-mod"}elseif($WorldPhase){"campaign-world-phase-mod"}elseif($TwoStrikes){"campaign-two-strikes-mod"}elseif($WorldReady -or $RejectWorldReady){"campaign-world-ready-mod"}elseif($WorldTravel){"campaign-independent-travel-mod"}elseif($MoveReceipt -or $RejectMoveReceipt){"campaign-host-step-receipt-mod"}elseif($HostStep){"campaign-host-step-mod"}elseif($GuestFinish){'campaign-guest-finish-mod'}elseif($ResultHealth){'campaign-result-health-mod'}elseif($StarterKit){'campaign-starter-kit-mod'}elseif($VitalsProjection){'campaign-vitals-projection-mod'}else{'campaign-result-receipt-mod'}
    Copy-Item -LiteralPath (Join-Path $build $overlay) -Destination (Join-Path $dir 'mod') -Recurse
    if ($OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster) {
        & (Join-Path $PSScriptRoot 'update_campaign_encounter_cancel_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($HostDeclinesOffer -and $role -eq 'A') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAHostDeclinesOffer <- true;' -Encoding utf8 }
    if ($TrackPeerTravel) {
        & (Join-Path $PSScriptRoot 'update_campaign_live_travel_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($VariableRoster) {
        & (Join-Path $PSScriptRoot 'update_campaign_safe_startup_peer_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ProtectBattleSettlement -or $RejectHostSettlement) {
        & (Join-Path $PSScriptRoot 'update_campaign_settlement_preflight_overlay_qa.ps1') (Join-Path $dir 'mod')
        if ($RejectHostSettlement -and $role -eq 'A') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectHostSettlement <- true;' -Encoding utf8 }
    }
    if ($ExpandHostRoster) {
        & (Join-Path $PSScriptRoot 'update_campaign_expanded_host_roster_overlay_qa.ps1') (Join-Path $dir 'mod')
    }
    if ($ContractCatalog) {
        & (Join-Path $PSScriptRoot 'update_campaign_contract_catalog_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ContractRefresh) {
        & (Join-Path $PSScriptRoot 'update_campaign_contract_refresh_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ContractPreview) {
        & (Join-Path $PSScriptRoot 'update_campaign_contract_preview_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ContractCatalogUI -and $role -eq 'B') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_contract_catalog_event.nut') -Destination (Join-Path $dir 'mod\scripts\events\events\coop_contract_catalog_event.nut')
        & (Join-Path $PSScriptRoot 'update_campaign_contract_catalog_ui_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut') -AfterRefresh:$ContractRefresh
    }
    if ($ExtendedTravel) {
        & (Join-Path $PSScriptRoot 'update_campaign_extended_travel_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }

    if ($ContractPreviewUI -and $role -eq 'B') {
        $stockList=Join-Path $dir 'mod\scripts\events\events\coop_contract_catalog_event.nut'
        $choiceList=Join-Path $PSScriptRoot 'src\scripts\coop_contract_preview_choice_qa.nut'
        Copy-Item -LiteralPath $choiceList -Destination $stockList -Force
        & (Join-Path $PSScriptRoot 'update_campaign_contract_preview_ui_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ContractPreviewDetails) {
        if ($role -eq 'B') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_contract_preview_detail_qa.nut') -Destination (Join-Path $dir 'mod\scripts\events\events\coop_contract_preview_detail_qa.nut') }
        & (Join-Path $PSScriptRoot 'update_campaign_contract_preview_details_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($ContractVote) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_contract_vote_qa.nut') -Destination (Join-Path $dir 'mod\scripts\events\events\coop_contract_vote_qa.nut')
        & (Join-Path $PSScriptRoot 'update_campaign_contract_vote_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
        if ($DeclineContractVote -and $role -eq 'A') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQADeclineContractVote <- true;' -Encoding utf8 }
        if ($GuestDeclinesContractVote -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAGuestDeclinesContractVote <- true;' -Encoding utf8 }
    }
    if ($ContractNegotiationPrereq) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_contract_negotiation_gate.nut') -Destination (Join-Path $dir 'mod\scripts\coop_contract_negotiation_gate.nut')
        & (Join-Path $PSScriptRoot 'update_campaign_contract_negotiation_location_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($FreeMapDemo) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_free_map_route.nut') -Destination (Join-Path $dir 'mod\scripts\coop_free_map_route.nut')
        & (Join-Path $PSScriptRoot 'update_campaign_freemap_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
        $freeMapFlags=Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut'
        Add-Content -LiteralPath $freeMapFlags -Value 'this.getroottable().CoopQAFreeMapTravel <- true;' -Encoding utf8
        if ($FreeMapAutoRoute) {
            Add-Content -LiteralPath $freeMapFlags -Value 'this.getroottable().CoopQAFreeMapAutoRoute <- true;' -Encoding utf8
        }
    }
    if ($FreeMapProbeAfterLoss) {
        Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAFreeMapProbeAfterLoss <- true;' -Encoding utf8
    }
    if ($CoopMenuDemo) {
        $gameData=Join-Path $testRoot 'data\data_001.dat'
        $menuSource=Join-Path $testRoot 'local\vanilla-1.5.0.15\scripts\ui\screens\menu\modules\main_menu_module.nut'
        & (Join-Path $PSScriptRoot 'update_bbcoop_main_menu_qa.ps1') (Join-Path $dir 'mod') $gameData $menuSource
        $menuFlags=Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut'
        Add-Content -LiteralPath $menuFlags -Value 'this.getroottable().CoopQAMenuStart <- true;' -Encoding utf8
        if ($CoopMenuAutoPress) {
            Add-Content -LiteralPath $menuFlags -Value 'this.getroottable().CoopQAMenuAutoPress <- true;' -Encoding utf8
        }
    }
    if ($SharedPatrol) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_shared_patrol_qa.nut') -Destination (Join-Path $dir 'mod\scripts\coop_shared_patrol_qa.nut')
        & (Join-Path $PSScriptRoot 'update_campaign_shared_patrol_overlay_qa.ps1') (Join-Path $dir 'mod')
    }
    if ($PostPatrolTravel) {
        & (Join-Path $PSScriptRoot 'update_campaign_post_patrol_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($JourneyCheckpoint) {
        & (Join-Path $PSScriptRoot 'update_campaign_journey_checkpoint_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($AgreeJourneyCheckpoint -or $RejectJourneyAgreement) {
        & (Join-Path $PSScriptRoot 'update_campaign_journey_agreement_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
        if ($RejectJourneyAgreement -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectJourneyAgreement <- true;' -Encoding utf8 }
    }
    if ($GuestMarket -and $role -eq 'B') {
        if ($GuestHire) {throw 'GuestMarket and GuestHire use separate market/roster fixtures.'}
        & (Join-Path $PSScriptRoot 'update_campaign_guest_market_overlay_qa.ps1') (Join-Path $dir 'mod\scripts\states\world_state.nut')
    }
    if ($GuestHire -and $role -eq 'B') {
        $world = Join-Path $dir 'mod\scripts\states\world_state.nut'
        $wire = [IO.File]::ReadAllText($world).Replace("`r`n","`n")
        $fragment = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'src\scripts\coop_qa_guest_hire_function.nutfrag')).Replace("`r`n","`n")
        $at = "`tfunction coopQABootstrapSaveRoster( _s )"
        $loop = 'i < backgrounds.len(); i = ++i'
        $after = "`t`t`t`t"+'if (money != s.BaseMoney + 97) throw "bootstrap-guest-private-assets-failed";'
        if (!$wire.Contains($at) -or ([regex]::Matches($wire,[regex]::Escape($loop))).Count -ne 1 -or !$wire.Contains($after)) {throw 'guest hire overlay revision mismatch'}
        $wire = $wire.Replace($at,$fragment+"`n"+$at).Replace($loop,'i < 3; i = ++i').Replace($after,$after+"`n`t`t`t`tthis.coopQAHireGuestFourth();")
        [IO.File]::WriteAllText($world,$wire)
    }
    if ($AlternateMove) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAAlternateHostMove <- true;' -Encoding utf8 }
    if ($DeclineOffer -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQADeclineOffer <- true;' -Encoding utf8 }
    if ($RejectOpponentSource -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectOpponentSource <- true;' -Encoding utf8 }
    if ($RejectWorldReady -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectTravelReady <- true;' -Encoding utf8 }
    if ($RejectMoveReceipt -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectMoveReceipt <- true;' -Encoding utf8 }
    if ($RejectReceipt -and $role -eq 'B') { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQARejectBattleReceipt <- true;' -Encoding utf8 }
    if ($HoldAfterOpening) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQAHoldAfterOpening <- true;' -Encoding utf8 }
    if ($ManualAttack) { Add-Content -LiteralPath (Join-Path $dir 'mod\scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQACampaignManualAttack <- true;' -Encoding utf8 }
    $relative = "$role\profile\Documents\Battle Brothers\savegames"
    $incoming = if ($role -eq 'B') { $ReceivedHostImage } else { $expectedHostImage }
    if ($role -eq 'B') { Write-Output "BOOTSTRAP_GUEST_STAGED_SHA256=$expectedImageHash" }
    $outdir = Join-Path $run $relative
    New-Item -ItemType Directory -Path $outdir -Force | Out-Null
    $staged = Join-Path $outdir "bbcoop_qa_roundtrip_$role.sav"
    Copy-Item -LiteralPath $incoming -Destination $staged
    if ((Get-FileHash -LiteralPath $incoming).Hash -ne (Get-FileHash -LiteralPath $staged).Hash) {
        throw "$role staged save does not match the verified test profile"
    }
}
@("mode=host", "seed=$seed", "port=$port", "secret=$secret", 'allow_lan=false') |
    Set-Content -LiteralPath (Join-Path $run 'A\coop-session.cfg') -Encoding ascii
@('mode=join', "seed=$seed", "port=$port", 'local_port=0', 'host=127.0.0.1', "secret=$secret") |
    Set-Content -LiteralPath (Join-Path $run 'B\coop-session.cfg') -Encoding ascii

if ($PeerWatch -or $HoldAfterOpening -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster) {
    foreach ($role in @('A','B')) {
        Add-Content -LiteralPath (Join-Path $run "$role\coop-session.cfg") -Value 'peer_watch=true' -Encoding ascii
    }
}
$launcher = Join-Path $build 'bb-coop-launcher.exe'
$started = @()
try {
    foreach ($role in @('A', 'B')) {
        $launchArgs = @($testRoot, (Join-Path $run "$role\bb-coop-bridge.dll"), '--launch', '--anchor-hwnd', [string]$chat.MainWindowHandle)
        if (-not $Visible) { $launchArgs += '--minimized' }
        & $launcher @launchArgs
        if ($LASTEXITCODE -ne 0) { throw "Launcher failed for $role" }
        $dll=Join-Path $run "$role\bb-coop-bridge.dll"
        $candidates=@()
        for ($attempt=0;$attempt -lt 60 -and $candidates.Count -eq 0;$attempt++) {
            $candidates=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue | Where-Object {
                $_.Path -ceq $testExe -and $_.Id -notin $started -and
                    @($_.Modules | Where-Object FileName -CEq $dll).Count -eq 1
            })
            if ($candidates.Count -eq 0) { Start-Sleep -Milliseconds 250 }
        }
        if ($candidates.Count -ne 1) { throw "Could not identify the isolated $role client by its bridge path" }
        $started += [int]$candidates[0].Id
    }
    @{ run = $run; pids = $started; testExe = $testExe; port = $port; seed = $seed; sourceRun = $SourceRun; receivedHostImage = $ReceivedHostImage; receivedHostImageHash = $expectedImageHash; guestFinish = [bool]($GuestFinish -or $HostStep -or $MoveReceipt -or $RejectMoveReceipt -or $WorldTravel -or $WorldReady -or $RejectWorldReady -or $TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); hostStep = [bool]($HostStep -or $MoveReceipt -or $RejectMoveReceipt -or $WorldTravel -or $WorldReady -or $RejectWorldReady -or $TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); moveReceipt = [bool]($MoveReceipt -or $RejectMoveReceipt -or $WorldTravel -or $WorldReady -or $RejectWorldReady -or $TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); worldTravel = [bool]($WorldTravel -or $WorldReady -or $RejectWorldReady -or $TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); worldReady = [bool]($WorldReady -or $RejectWorldReady -or $TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); twoStrikes = [bool]($TwoStrikes -or $WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); worldPhase = [bool]($WorldPhase -or $EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); enemyTurn = [bool]($EnemyTurn -or $GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); gearState = [bool]($GearState -or $GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); gearResult = [bool]($GearResult -or $RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); rangedTurn = [bool]($RangedTurn -or $WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); worldOpponent = [bool]($WorldOpponent -or $NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); nativeLoot = [bool]($NativeLoot -or $PeerWatch -or $HoldAfterOpening -or $NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); nativeTerrain = [bool]($NativeTerrain -or $OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); hostDeclinesOffer = [bool]$HostDeclinesOffer; opponentOffer = [bool]($OpponentOffer -or $DeclineOffer -or $FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); twoBattles = [bool]$TwoBattles; alternateMove = [bool]$AlternateMove; flexibleMove = [bool]($FlexibleMove -or $AlternateMove -or $BothMove -or $VariableRoster); bothMove = [bool]($BothMove -or $VariableRoster); variableRoster = [bool]$VariableRoster; guestHire = [bool]$GuestHire; trackPeerTravel = [bool]$TrackPeerTravel; extendedTravel = [bool]$ExtendedTravel; contractCatalog = [bool]$ContractCatalog; contractCatalogUI = [bool]$ContractCatalogUI; contractRefresh = [bool]$ContractRefresh; contractPreview = [bool]$ContractPreview; contractPreviewUI = [bool]$ContractPreviewUI; contractPreviewDetails = [bool]$ContractPreviewDetails; contractVote=[bool]$ContractVote; declineContractVote=[bool]$DeclineContractVote; guestDeclinesContractVote=[bool]$GuestDeclinesContractVote; contractNegotiationPrereq=[bool]$ContractNegotiationPrereq; coopMenuDemo=[bool]$CoopMenuDemo; coopMenuAutoPress=[bool]$CoopMenuAutoPress; freeMapDemo=[bool]$FreeMapDemo;freeMapAutoRoute=[bool]$FreeMapAutoRoute;freeMapProbeAfterLoss=[bool]$FreeMapProbeAfterLoss; sharedPatrol = [bool]$SharedPatrol; postPatrolTravel = [bool]$PostPatrolTravel; journeyCheckpoint = [bool]$JourneyCheckpoint; agreeJourneyCheckpoint = [bool]($AgreeJourneyCheckpoint -or $RejectJourneyAgreement); rejectJourneyAgreement = [bool]$RejectJourneyAgreement; journeyAgreementTransportFrontier = [bool]($AgreeJourneyCheckpoint -or $RejectJourneyAgreement); declineOffer = [bool]$DeclineOffer; expandHostRoster = [bool]$ExpandHostRoster; protectBattleSettlement = [bool]($ProtectBattleSettlement -or $RejectHostSettlement); rejectHostSettlement = [bool]$RejectHostSettlement; guestMarket = [bool]$GuestMarket; peerWatch = [bool]($PeerWatch -or $HoldAfterOpening); holdAfterOpening = [bool]$HoldAfterOpening; rejectMoveReceipt = [bool]$RejectMoveReceipt } |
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
