[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_native_terrain_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.opponentOffer) { throw 'Expected an explicit encounter prompt run.' }
$ids=@{}
foreach ($role in @('A','B')) {
    $text=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $shown=[regex]::Matches($text,"COOP_QA_CAMPAIGN_OFFER_SHOWN role=party_$role host=(\d+)")
    $agreed=[regex]::Matches($text,"COOP_QA_CAMPAIGN_OFFER_DECISION role=party_$role accept=true")
    $committed=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED role=party_$role host=(\d+)")
    if ($shown.Count -ne 1 -or $agreed.Count -ne 1 -or $committed.Count -ne 1 -or
        $shown[0].Index -gt $agreed[0].Index -or $agreed[0].Index -gt $committed[0].Index -or
        $shown[0].Groups[1].Value -cne $committed[0].Groups[1].Value) {
        throw "$role did not explicitly approve the same shown enemy before battle."
    }
    $ids[$role]=$shown[0].Groups[1].Value
}
if ($ids.A -cne $ids.B) { throw 'The players approved different fights.' }
"Encounter offer QA passed: both stock event screens approved the same enemy, ID $($ids.A)."
