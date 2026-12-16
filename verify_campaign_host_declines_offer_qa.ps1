[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.hostDeclinesOffer -or !$m.opponentOffer) {throw 'Expected explicit encounter refused by the host.'}
$logs=@{}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $logs[$role]=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    if ($logs[$role] -match 'COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED|COOP_QA_CAMPAIGN_TACTICAL_LOCAL|COOP_QA_CAMPAIGN_RETURN|COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED|COOP_QA_BOOTSTRAP_FAILED|Script Error' -or
        (Test-Path -LiteralPath (Join-Path $base "savegames\bbcoop_qa_campaign_result_$role.sav"))) {
        throw "$role started a refused fight, got loot, saved a result, or failed."
    }
}
$shown=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_OFFER_SHOWN role=party_A host=(\d+)')
$decision=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_OFFER_DECISION role=party_A accept=false')
$hostCancel=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_OFFER_DECLINED_LOCAL role=party_A host=(\d+) alive=true phase=WORLD')
$guest=[regex]::Matches($logs.B,'COOP_QA_CAMPAIGN_OFFER_DECLINED_BY_HOST guest=(\d+) phase=WORLD')
if ($shown.Count -ne 1 -or $decision.Count -ne 1 -or $hostCancel.Count -ne 1 -or $guest.Count -ne 1 -or
    $shown[0].Index -ge $decision[0].Index -or $decision[0].Index -ge $hostCancel[0].Index -or
    $hostCancel[0].Groups[1].Value -cne $shown[0].Groups[1].Value -or
    $guest[0].Groups[1].Value -cne $hostCancel[0].Groups[1].Value -or
    $logs.B -match 'COOP_QA_CAMPAIGN_OFFER_SHOWN role=party_B|COOP_QA_CAMPAIGN_WORLD_OPPONENT_SEEN') {
    throw 'The host refusal was not confirmed by both clients for the same living party.'
}
"BB_HOST_DECLINE=PASS opponent=$($hostCancel[0].Groups[1].Value) bothWorld=true"
