[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_health_result_qa.ps1') $RunDirectory
$manifest=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$manifest.worldTravel) { throw 'Not an independent-travel campaign run' }

$positions=@{}; $enemies=@{}
foreach ($role in 'A','B') {
    $text=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $local=if($role -eq 'A'){124}else{122}
    $remote=if($role -eq 'A'){122}else{124}
    $walk=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_ARRIVED role=party_$role at=$local,-4")
    $see=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_WITNESS role=party_$role remote=$remote,-4 snapshot=(W1;seq=\d+;seed=20261206;A=124,-4;B=122,-4;tick=\d+)")
    $battle=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_ENTER role=party_$role")
    if ($walk.Count -ne 1 -or $see.Count -ne 1 -or $battle.Count -ne 1 -or
        $walk[0].Index -gt $see[0].Index -or $see[0].Index -gt $battle[0].Index) {
        throw "$role did not see both party positions after real navigation and before the battle"
    }
    if ($manifest.worldReady) {
        $readyName=if($role -eq 'A'){'COOP_QA_CAMPAIGN_WORLD_READY_VERIFIED'}else{'COOP_QA_CAMPAIGN_WORLD_READY_SENT'}
        $accepted=[regex]::Matches($text,"$readyName snapshot=(\d+)")
        $commit=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_READY_COMMITTED role=party_$role snapshot=(\d+)")
        $seq=[regex]::Match($see[0].Groups[1].Value,'W1;seq=(\d+);').Groups[1].Value
        if ($accepted.Count -ne 1 -or $commit.Count -ne 1 -or
            $accepted[0].Groups[1].Value -cne $seq -or $commit[0].Groups[1].Value -cne $seq -or
            $accepted[0].Index -lt $see[0].Index -or $commit[0].Index -lt $accepted[0].Index -or
            $battle[0].Index -lt $commit[0].Index) {
            throw "$role entered without the exact confirmed world readiness"
        }
    }
    if ($manifest.worldPhase) {
        $at=$see[0].Groups[1].Value
        $hour=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_HOUR_MATCH role=party_$role tick=1")
        $started=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_PHASE role=party_$role phase=BATTLE")
        $blocked=[regex]::Matches($text,"COOP_QA_CAMPAIGN_CLOCK_ADVANCE_BLOCKED role=party_$role")
        $ended=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_PHASE role=party_$role phase=WORLD")
        if (!$at.EndsWith(';tick=1') -or $hour.Count -ne 1 -or $started.Count -ne 1 -or
            $blocked.Count -ne 1 -or $ended.Count -ne 1 -or
            $hour[0].Index -gt $started[0].Index -or $started[0].Index -gt $battle[0].Index -or
            $blocked[0].Index -lt $battle[0].Index -or $blocked[0].Index -gt $ended[0].Index -or
            $ended[0].Index -gt $text.IndexOf("COOP_QA_CAMPAIGN_RETURN role=party_$role", [StringComparison]::Ordinal)) {
            throw "$role did not see and enforce the authoritative world/battle phase"
        }
    }
    if ($manifest.enemyTurn) {
        $started=[regex]::Matches($text,"COOP_QA_CAMPAIGN_ENEMY_STARTED role=party_$role ap=\d+")
        $acted=[regex]::Matches($text,"COOP_QA_CAMPAIGN_ENEMY_ACTION role=party_$role ap=(\d+):(\d+) hp=(\d+):(\d+) armor=(\d+):(\d+) witness=([^<]+)")
        $handoff=[regex]::Matches($text,"COOP_QA_CAMPAIGN_ENEMY_HANDOFF role=party_$role owner=party_B slot=1 epoch=3")
        $receipt=if($role -eq 'A'){'COOP_QA_CAMPAIGN_ENEMY_VERIFIED'}else{'COOP_QA_CAMPAIGN_ENEMY_SENT'}
        $ack=$text.IndexOf($receipt, [StringComparison]::Ordinal)
        if ($started.Count -ne 1 -or $acted.Count -ne 1 -or $handoff.Count -ne 1 -or
            $started[0].Index -lt $battle[0].Index -or $started[0].Index -gt $acted[0].Index -or
            $ack -lt $acted[0].Index -or $handoff[0].Index -lt $ack -or
            [int]$acted[0].Groups[1].Value -le [int]$acted[0].Groups[2].Value -or
            ([int]$acted[0].Groups[3].Value -le [int]$acted[0].Groups[4].Value -and
             [int]$acted[0].Groups[5].Value -le [int]$acted[0].Groups[6].Value)) {
            throw "$role did not see a matching native enemy turn dealing HP or armor damage before the guest turn"
        }
        $enemies[$role]=($acted[0].Groups | Select-Object -Skip 1 -ExpandProperty Value) -join '|'
    }
    $positions[$role]=$see[0].Groups[1].Value
}
if ($positions.A -cne $positions.B) { throw 'Peers finished on different world snapshots' }
if ($manifest.enemyTurn) {
    if ($enemies.A -cne $enemies.B) { throw 'Clients saw different outcomes from the enemy turn' }
    'Campaign AI QA passed: native enemy damage matched before both clients handed control to the guest.'
}
'Campaign independent travel QA passed: two navigated positions, reciprocal verified markers, then the common battle.'
