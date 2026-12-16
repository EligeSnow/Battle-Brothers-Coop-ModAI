[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_gear_result_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.rangedTurn) { throw 'Expected a separate guest ranged-turn scenario' }
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $handoff=[regex]::Matches($log,"COOP_QA_CAMPAIGN_RANGED_HANDOFF_APPLIED role=party_$role slot=3 epoch=4")
    $ammo=[regex]::Matches($log,"COOP_QA_CAMPAIGN_RANGED_AMMO role=party_$role before=8 after=8 unloaded=true")
    $saved=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GEAR_APPLIED role=party_$role armorLoss100=\d+ kit=([^<]+)")
    if ($handoff.Count -ne 1 -or $ammo.Count -ne 1 -or $saved.Count -ne 1 -or
        $handoff[0].Index -gt $ammo[0].Index -or $ammo[0].Index -gt $saved[0].Index) {
        throw "$role did not see the guest's different actor and the same exact shot outcome"
    }
    if ($role -eq 'B') {
        $brothers=$saved[0].Groups[1].Value -split '\|'
        $counted = $false
        foreach ($entry in ($brothers[2] -split ',')) {
            $fields=$entry -split ':'
            if ($fields.Length -eq 6 -and $fields[0] -eq '5' -and
                $fields[4] -eq '8' -and $fields[5] -eq '10') { $counted=$true }
        }
        if (!$counted) { throw 'Guest campaign did not preserve bolts waiting for reload' }
    }
}
'Campaign ranged QA passed: different owned actor, actual asynchronous shot, unloaded weapon with quiver unchanged by vanilla rules, and campaign settlement.'
