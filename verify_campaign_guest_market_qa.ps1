[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.guestMarket) { throw 'Expected a market purchase campaign.' }
& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory
function Load-Log($role) {
    return Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
}
$a=Load-Log A
$b=Load-Log B
$hostBootstrap=[regex]::Matches($a,'COOP_QA_BOOTSTRAP_HOST_CONFIRMED frames=\d+ money=(\d+)')
$movement=[regex]::Matches($b,'COOP_QA_CAMPAIGN_MARKET_PURCHASE role=party_B town=(\d+) item=([a-z0-9_.]+) before=(\d+) price=(\d+) after=(\d+) stash=(\d+):(\d+)')
$hostReturn=[regex]::Matches($a,'COOP_QA_CAMPAIGN_RETURN role=party_A roster=[A-F0-9,]+ moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)')
$guestReturn=[regex]::Matches($b,'COOP_QA_CAMPAIGN_RETURN role=party_B roster=[A-F0-9,]+ moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)')
if ($a -match 'COOP_QA_CAMPAIGN_MARKET_PURCHASE' -or
    $hostBootstrap.Count -ne 1 -or $movement.Count -ne 1 -or $hostReturn.Count -ne 1 -or $guestReturn.Count -ne 1) {
    throw 'Missing or duplicate market order or return evidence.'
}
$hostBefore=[int]$hostBootstrap[0].Groups[1].Value
$before=[int]$movement[0].Groups[3].Value
$price=[int]$movement[0].Groups[4].Value
$after=[int]$movement[0].Groups[5].Value
$oldCount=[int]$movement[0].Groups[6].Value
$count=[int]$movement[0].Groups[7].Value
if ($price -le 0 -or $after -ne ($before-$price) -or $before -ne ($hostBefore+97) -or
    $count -ne ($oldCount+1) -or [int]$hostReturn[0].Groups[1].Value -ne $hostBefore -or
    [int]$guestReturn[0].Groups[1].Value -ne $after -or
    [int]$guestReturn[0].Groups[3].Value -ne ($after+[int]$guestReturn[0].Groups[2].Value)) {
    throw 'The market order did not transfer one item and debit only the guest.'
}
"BB_GUEST_MARKET=PASS item=$($movement[0].Groups[2].Value) paid=$price guestBefore=$before guestAfter=$after guestStash=$count hostUnaffected=$hostBefore"
