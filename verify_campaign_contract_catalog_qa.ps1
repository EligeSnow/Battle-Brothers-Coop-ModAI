[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.contractCatalog) {throw 'Expected authenticated read-only contract catalog test.'}
& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory
$facts=@{}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $row=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CONTRACT_CATALOG role=party_$role rev=1 count=(\d+) bytes=(\d+) digest=(\d+) nativeUnchanged=true")
    $travel=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_STARTED role=party_$role")
    if ($row.Count -ne 1 -or $travel.Count -ne 1 -or $row[0].Index -ge $travel[0].Index -or
        [int]$row[0].Groups[1].Value -le 0 -or [int]$row[0].Groups[2].Value -gt 16000) {
        throw "$role did not see a bounded, nonempty catalog before campaign travel."
    }
    $facts[$role]=($row[0].Groups.Value | Select-Object -Skip 1) -join ','
}
if ($facts.A -cne $facts.B) {throw 'The two clients did not see the same offer set.'}
"BB_CONTRACT_CATALOG=PASS offers,bytes,digest=$($facts.A)"
