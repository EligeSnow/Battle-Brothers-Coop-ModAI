[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$SourceRun,
    [switch]$EnemyTurn,
    [switch]$RangedTurn,
    [switch]$Offer,
    [switch]$Series,
    [switch]$GuestHire,
    [switch]$HostDeclinesOffer,
    [switch]$TrackPeerTravel,
    [switch]$ExtendedTravel,
    [switch]$ExpandHostRoster,
    [switch]$ProtectBattleSettlement,
    [switch]$GuestMarket,
    [switch]$ContractCatalog,
    [switch]$ContractCatalogUI,
    [switch]$ContractRefresh,
    [switch]$LatestContractCatalogUI,
    [switch]$ContractPreview,
    [switch]$ContractPreviewUI,
    [switch]$ContractPreviewDetails,
    [switch]$ContractVote,
    [switch]$DeclineContractVote,
    [switch]$GuestDeclinesContractVote,
    [switch]$SharedPatrol,
    [switch]$PostPatrolTravel,
    [switch]$JourneyCheckpoint,
    [switch]$AgreeJourneyCheckpoint,
    [switch]$RejectJourneyAgreement,
    [switch]$DeclineSharedPatrol,
    [switch]$TransferGuestSave
)

$ErrorActionPreference='Stop'
if (@(@($EnemyTurn,$RangedTurn,$Offer,$Series,$GuestHire,$HostDeclinesOffer,$TrackPeerTravel,$ExtendedTravel,$ExpandHostRoster,$ProtectBattleSettlement,$GuestMarket,$ContractCatalog,$ContractCatalogUI,$ContractRefresh,$LatestContractCatalogUI,$ContractPreview,$ContractPreviewUI,$ContractPreviewDetails,$ContractVote,$DeclineContractVote,$GuestDeclinesContractVote,$SharedPatrol,$DeclineSharedPatrol,$PostPatrolTravel,$JourneyCheckpoint,$AgreeJourneyCheckpoint,$RejectJourneyAgreement) | Where-Object { $_ }).Count -gt 1) {
    throw 'Select only one test scenario.'
}
if (($HostDeclinesOffer -or $DeclineSharedPatrol -or $RejectJourneyAgreement) -and $TransferGuestSave) {throw 'No guest save transfer is expected in the selected negative scenario.'}
$root='C:\Games\Battle Brothers - COOP TEST'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$docs=Join-Path $build 'qa-runs'
$testExe=Join-Path $root 'win32\BattleBrothers.exe'

function Read-QARunPath($output) {
    $paths=@($output | Where-Object { $_ -is [string] -and $_.StartsWith('QA_RUN=',[StringComparison]::Ordinal) })
    if ($paths.Count -ne 1) { throw 'Expected one pinned QA run' }
    $run=(Resolve-Path -LiteralPath $paths[0].Substring(7)).ProviderPath
    if ((Split-Path -Parent $run) -cne $docs -or
        (Split-Path -Leaf $run) -cnotmatch '^\d{8}-\d{6}-\d{4}$') {
        throw 'Returned directory is not an isolated QA run'
    }
    return $run
}

function Stop-QAClients([string]$run) {
    if (!$run) { return }
    $manifestPath=Join-Path $run 'manifest.json'
    $file=Get-Item -LiteralPath $manifestPath
    $manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($run -cne $manifest.run -or $manifest.testExe -cne $testExe -or
        @($manifest.pids).Count -ne 2) { throw 'Cannot identify the two isolated QA clients' }
    foreach ($id in $manifest.pids) {
        $process=Get-Process -Id $id -ErrorAction SilentlyContinue
        if ($null -eq $process) { continue }
        if ($process.Path -cne $testExe -or
            [Math]::Abs(($file.CreationTime - $process.StartTime).TotalSeconds) -gt 15) {
            throw "Refusing to close process $($id): identity or time differs from the QA manifest"
        }
        $null=$process.CloseMainWindow()
        if (!$process.WaitForExit(6000)) { throw "QA client $id did not close normally" }
    }
}

function Wait-QAProof([string]$run, [string]$stage) {
    $deadline=(Get-Date).AddSeconds(125)
    do {
        $matched=0
        foreach ($role in @('A','B')) {
            $logPath=Join-Path $run "$role\profile\Documents\Battle Brothers\log.html"
            if (!(Test-Path -LiteralPath $logPath)) { continue }
            $log=Get-Content -LiteralPath $logPath -Raw -ErrorAction SilentlyContinue
            if ($log -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|COOP_QA_BOOTSTRAP_FAILED|Script Error') {
                $summary=[regex]::Matches($log,'COOP_QA_(?:CAMPAIGN_TACTICAL_FAILED|BOOTSTRAP_FAILED)[^<]+|Script Error') |
                    Select-Object -Last 3 -ExpandProperty Value
                throw "$stage $role reported: $($summary -join '; ')"
            }
            $pattern=if($stage -eq 'RETURN' -and $Series){"COOP_QA_CAMPAIGN_RETURN role=party_$role [^<]+stage=2"}else{"COOP_QA_CAMPAIGN_$stage role=party_$role"}
            if ($stage -eq 'HOST_DECLINE') {
                $pattern=if ($role -eq 'A') {'COOP_QA_CAMPAIGN_OFFER_DECLINED_LOCAL role=party_A host=\d+ alive=true phase=WORLD'} else {'COOP_QA_CAMPAIGN_OFFER_DECLINED_BY_HOST guest=\d+ phase=WORLD'}
            }
            if ($stage -eq 'PATROL_DECLINE') {
                $pattern=if ($role -eq 'A') {'COOP_QA_CAMPAIGN_OFFER_DECLINED_BY_GUEST host=\d+ alive=true'} else {'COOP_QA_CAMPAIGN_OFFER_DECLINE_SENT role=party_B'}
            }
            if ($log -match $pattern) { $matched++ }
        }
        if ($matched -eq 2) { return }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)
    throw "Both isolated clients did not complete $stage in time"
}

$run1=$null; $run2=$null
try {
    if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) {
        throw 'Close your running Battle Brothers before the isolated tests'
    }
    $transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $SourceRun)
    $transfer | Write-Output
    $received=@($transfer | Where-Object { $_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal) })
    if ($received.Count -ne 1) { throw 'No unique authenticated bootstrap image was returned' }
    $image=$received[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)

    $out=@(& (Join-Path $PSScriptRoot 'start_campaign_wire_import_qa.ps1') -SourceRun $SourceRun -ReceivedHostImage $image -WorldPhase:(!$EnemyTurn -and !$RangedTurn -and !$Offer -and !$Series -and !$GuestHire -and !$HostDeclinesOffer -and !$TrackPeerTravel -and !$ExtendedTravel -and !$ExpandHostRoster -and !$ProtectBattleSettlement -and !$GuestMarket -and !$ContractCatalog -and !$ContractCatalogUI -and !$ContractRefresh -and !$LatestContractCatalogUI -and !$ContractPreview -and !$ContractPreviewUI -and !$ContractPreviewDetails -and !$ContractVote -and !$DeclineContractVote -and !$GuestDeclinesContractVote -and !$SharedPatrol -and !$DeclineSharedPatrol -and !$PostPatrolTravel -and !$JourneyCheckpoint -and !$AgreeJourneyCheckpoint -and !$RejectJourneyAgreement) -EnemyTurn:$EnemyTurn -RangedTurn:$RangedTurn -OpponentOffer:$Offer -TwoBattles:$Series -GuestHire:$GuestHire -HostDeclinesOffer:$HostDeclinesOffer -TrackPeerTravel:$TrackPeerTravel -ExtendedTravel:$ExtendedTravel -ExpandHostRoster:$ExpandHostRoster -ProtectBattleSettlement:$ProtectBattleSettlement -GuestMarket:$GuestMarket -ContractCatalog:$ContractCatalog -ContractCatalogUI:($ContractCatalogUI -or $LatestContractCatalogUI) -ContractRefresh:($ContractRefresh -or $LatestContractCatalogUI) -ContractPreview:$ContractPreview -ContractPreviewUI:$ContractPreviewUI -ContractPreviewDetails:$ContractPreviewDetails -ContractVote:$ContractVote -DeclineContractVote:$DeclineContractVote -GuestDeclinesContractVote:$GuestDeclinesContractVote -SharedPatrol:($SharedPatrol -or $DeclineSharedPatrol) -DeclineOffer:$DeclineSharedPatrol -PostPatrolTravel:$PostPatrolTravel -JourneyCheckpoint:$JourneyCheckpoint -AgreeJourneyCheckpoint:$AgreeJourneyCheckpoint -RejectJourneyAgreement:$RejectJourneyAgreement)
    $out | Write-Output
    $run1=Read-QARunPath $out
    if ($DeclineSharedPatrol) {
        Wait-QAProof $run1 'PATROL_DECLINE'
        & (Join-Path $PSScriptRoot 'verify_campaign_shared_patrol_declined_qa.ps1') $run1
        'BB_LOCAL_CAMPAIGN_REGRESSION=PASS'
        return
    }
    if ($HostDeclinesOffer) {
        Wait-QAProof $run1 'HOST_DECLINE'
        & (Join-Path $PSScriptRoot 'verify_campaign_host_declines_offer_qa.ps1') $run1
        'BB_LOCAL_CAMPAIGN_REGRESSION=PASS'
        return
    }
    Wait-QAProof $run1 'RETURN'
    if ($RejectJourneyAgreement) { Wait-QAProof $run1 'JOURNEY_AGREEMENT_REJECT' }
    if ($PostPatrolTravel -or $JourneyCheckpoint -or $AgreeJourneyCheckpoint) { Wait-QAProof $run1 'POST_PATROL_ARRIVED' }
    if ($GuestHire) {
        & (Join-Path $PSScriptRoot 'verify_campaign_guest_hire_qa.ps1') $run1
    } elseif ($TrackPeerTravel -or $ExtendedTravel) {
        & (Join-Path $PSScriptRoot 'verify_campaign_live_travel_qa.ps1') $run1
    } elseif ($ExpandHostRoster) {
        & (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $run1
    } elseif ($ProtectBattleSettlement) {
        & (Join-Path $PSScriptRoot 'verify_campaign_settlement_preflight_qa.ps1') $run1
    } elseif ($GuestMarket) {
        & (Join-Path $PSScriptRoot 'verify_campaign_guest_market_qa.ps1') $run1
    } elseif ($ContractVote -or $DeclineContractVote -or $GuestDeclinesContractVote) {
        & (Join-Path $PSScriptRoot 'verify_campaign_contract_vote_qa.ps1') $run1
    } elseif ($ContractCatalog -or $ContractCatalogUI -or $ContractRefresh -or $LatestContractCatalogUI -or $ContractPreview -or $ContractPreviewUI -or $ContractPreviewDetails) {
        & (Join-Path $PSScriptRoot 'verify_campaign_contract_catalog_qa.ps1') $run1
    } elseif ($SharedPatrol) {
        & (Join-Path $PSScriptRoot 'verify_campaign_shared_patrol_qa.ps1') $run1
    } elseif ($AgreeJourneyCheckpoint -or $RejectJourneyAgreement) {
        & (Join-Path $PSScriptRoot 'verify_campaign_journey_agreement_qa.ps1') $run1
    } elseif ($PostPatrolTravel -or $JourneyCheckpoint) {
        & (Join-Path $PSScriptRoot 'verify_campaign_post_patrol_travel_qa.ps1') $run1
    } elseif ($Series) {
        & (Join-Path $PSScriptRoot 'verify_campaign_two_battles_qa.ps1') $run1
    } elseif ($Offer) {
        & (Join-Path $PSScriptRoot 'verify_campaign_opponent_offer_qa.ps1') $run1
    } elseif ($RangedTurn) {
        & (Join-Path $PSScriptRoot 'verify_campaign_ranged_turn_qa.ps1') $run1
    } else {
        & (Join-Path $PSScriptRoot 'verify_campaign_independent_travel_qa.ps1') $run1
    }
    Stop-QAClients $run1
    $finished=$run1
    $run1=$null

    $out=@(& (Join-Path $PSScriptRoot 'start_campaign_result_rejoin_qa.ps1') -SourceRun $finished -TransferGuestSave:$TransferGuestSave -ProveDamagedGuestIsRejected:$TransferGuestSave -UseJourneyCheckpoint:($JourneyCheckpoint -or $AgreeJourneyCheckpoint))
    $out | Write-Output
    $run2=Read-QARunPath $out
    Wait-QAProof $run2 'REJOIN'
    & (Join-Path $PSScriptRoot 'verify_campaign_result_rejoin_qa.ps1') $run2
    Stop-QAClients $run2
    $run2=$null
    'BB_LOCAL_CAMPAIGN_REGRESSION=PASS'
} finally {
    if ($run1) { Stop-QAClients $run1 }
    if ($run2) { Stop-QAClients $run2 }
}
