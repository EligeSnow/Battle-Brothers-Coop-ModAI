[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.sharedPatrol -or !$m.declineOffer) {throw 'Expected a co-op patrol declined by the guest.'}
$logs=@{}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $logs[$role]=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    if ($logs[$role] -match 'COOP_QA_CAMPAIGN_PATROL_ACTIVE|COOP_QA_CAMPAIGN_PATROL_COMPLETE|COOP_QA_CAMPAIGN_TACTICAL_ENTER|COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED|COOP_QA_CAMPAIGN_WORLD_OPPONENT_RETIRED|COOP_QA_BOOTSTRAP_FAILED|Script Error' -or
        (Test-Path -LiteralPath (Join-Path $base "savegames\bbcoop_qa_campaign_result_$role.sav"))) {
        throw "$role changed campaign state for a declined shared patrol."
    }
}
$hostOffer=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_OFFER_SHOWN role=party_A host=(\d+)')
$guestOffer=[regex]::Matches($logs.B,'COOP_QA_CAMPAIGN_OFFER_SHOWN role=party_B host=(\d+)')
$hostRefusal=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_OFFER_DECLINED_BY_GUEST host=(\d+) alive=true')
if ($hostOffer.Count -ne 1 -or $guestOffer.Count -ne 1 -or $hostRefusal.Count -ne 1 -or
    $hostOffer[0].Groups[1].Value -cne $guestOffer[0].Groups[1].Value -or
    $hostOffer[0].Groups[1].Value -cne $hostRefusal[0].Groups[1].Value -or
    $logs.A -notmatch 'COOP_QA_CAMPAIGN_OFFER_DECISION role=party_A accept=true' -or
    $logs.B -notmatch 'COOP_QA_CAMPAIGN_OFFER_DECISION role=party_B accept=false' -or
    $logs.B -notmatch 'COOP_QA_CAMPAIGN_OFFER_DECLINE_SENT role=party_B') {
    throw 'The guest did not decline the same patrol accepted by the host.'
}
"BB_SHARED_PATROL_DECLINED=PASS objective=$($hostOffer[0].Groups[1].Value)"
