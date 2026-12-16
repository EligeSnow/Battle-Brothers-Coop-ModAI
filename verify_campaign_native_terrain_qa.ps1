[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_native_loot_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.nativeTerrain) { throw 'Expected a tactical map derived from the world tile.' }
$checks=@{}
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $terrain=[regex]::Matches($log,"COOP_QA_CAMPAIGN_TERRAIN role=party_$role map=(tactical\.[a-z_]+) dims=(\d+,\d+) witness=(\d+,\d+)")
    if ($terrain.Count -ne 1 -or $terrain[0].Groups[1].Value -eq 'tactical.combat_basics' -or
        $terrain[0].Index -gt $log.IndexOf('COOP_QA_CAMPAIGN_TACTICAL_LOCAL',[StringComparison]::Ordinal)) {
        throw "$role did not generate the agreed native terrain before starting the tactical controls."
    }
    $checks[$role]=($terrain[0].Groups | Select-Object -Skip 1 -ExpandProperty Value) -join '|'
}
if ($checks.A -cne $checks.B) { throw 'Clients used different terrain templates or local tile witnesses.' }
"Campaign native terrain QA passed: $($checks.A)."
