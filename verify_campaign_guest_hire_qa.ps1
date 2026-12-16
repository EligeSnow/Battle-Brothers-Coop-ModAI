[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.guestHire -or !$m.variableRoster) { throw 'Expected an asymmetric-roster campaign with guest recruitment.' }

& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory

function Read-GameLog($role) {
    return Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
}
$a=Read-GameLog A
$b=Read-GameLog B
$hostBootstrap=[regex]::Matches($a,'COOP_QA_BOOTSTRAP_HOST_CONFIRMED frames=\d+ money=(\d+)')
$guestHire=[regex]::Matches($b,'COOP_QA_CAMPAIGN_RECRUITED role=party_B town=(\d+) id=(\d+) before=(\d+) price=(\d+) after=(\d+) roster=3:4 duplicate=REJECTED')
$hostReturn=[regex]::Matches($a,'COOP_QA_CAMPAIGN_RETURN role=party_A roster=[A-F0-9,]+ moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)')
$guestReturn=[regex]::Matches($b,'COOP_QA_CAMPAIGN_RETURN role=party_B roster=[A-F0-9,]+ moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)')
if ($a -match 'COOP_QA_CAMPAIGN_RECRUITED' -or
    $hostBootstrap.Count -ne 1 -or $guestHire.Count -ne 1 -or
    $hostReturn.Count -ne 1 -or $guestReturn.Count -ne 1) {
    throw 'Missing or duplicate recruitment or return evidence.'
}
$hostBefore=[int]$hostBootstrap[0].Groups[1].Value
$before=[int]$guestHire[0].Groups[3].Value
$price=[int]$guestHire[0].Groups[4].Value
$after=[int]$guestHire[0].Groups[5].Value
if ($price -le 0 -or $after -ne ($before-$price) -or $before -ne ($hostBefore+97) -or
    [int]$hostReturn[0].Groups[1].Value -ne $hostBefore -or
    [int]$guestReturn[0].Groups[1].Value -ne $after -or
    [int]$guestReturn[0].Groups[3].Value -ne ($after+[int]$guestReturn[0].Groups[2].Value)) {
    throw 'Recruitment was not charged exactly once to the guest company alone.'
}
"BB_GUEST_HIRE=PASS paid=$price guestBefore=$before guestAfter=$after hostUnaffected=$hostBefore"
