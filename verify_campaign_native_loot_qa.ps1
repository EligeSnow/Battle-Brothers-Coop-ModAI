[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_world_opponent_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.nativeLoot) { throw 'Expected a native opponent loot run.' }
$world=@{}; $shares=@{}
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $source=if($role -eq 'A'){'COOP_QA_CAMPAIGN_WORLD_OPPONENT_LOOT'}else{'COOP_QA_CAMPAIGN_WORLD_OPPONENT_LOOT_SEEN'}
    $total=[regex]::Matches($log,"$source host=(\d+) total=(\d+(?:,\d+){3})")
    $paid=[regex]::Matches($log,"COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED role=party_$role share=(\d+(?:,\d+){3}) before=(\d+(?:,\d+){3}) after=(\d+(?:,\d+){3})")
    if ($total.Count -ne 1 -or $paid.Count -ne 1 -or
        $paid[0].Index -lt $log.IndexOf('COOP_QA_CAMPAIGN_TACTICAL_RESULT_CONFIRMED',[StringComparison]::Ordinal) -or
        $paid[0].Index -gt $log.IndexOf("COOP_QA_CAMPAIGN_RETURN role=party_$role",[StringComparison]::Ordinal)) {
        throw "$role did not settle one native loot pool after victory and before saving."
    }
    $world[$role]=$total[0].Groups[1].Value + '|' + $total[0].Groups[2].Value
    $shares[$role]=$paid[0].Groups[1].Value -split ','
    $before=$paid[0].Groups[2].Value -split ','
    $after=$paid[0].Groups[3].Value -split ','
    for ($i=0;$i -lt 4;$i++) {
        if ([int]$before[$i] + [int]$shares[$role][$i] -ne [int]$after[$i]) {
            throw "$role was paid a different amount from its agreed private share."
        }
    }
}
if ($world.A -cne $world.B) { throw 'Players saw different native opponent resources.' }
$totals=(($world.A -split '\|')[1]) -split ','
for ($i=0;$i -lt 4;$i++) {
    if ([int]$shares.A[$i] + [int]$shares.B[$i] -ne [int]$totals[$i]) {
        throw 'Loot was duplicated, dropped or moved to the wrong company.'
    }
}
"Campaign loot QA passed: host $($shares.A -join ',') and guest $($shares.B -join ',') of $($totals -join ',') (money, ammo, parts, medicine)."
