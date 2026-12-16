param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_encounter_qa.ps1') $RunDirectory

$manifest=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
$attacks=@{}
$hash=@{}
foreach ($role in 'A','B') {
    $base = Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $restored=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_RESTORED role=party_$role names=([A-F0-9,]+) money=(\d+)")
    $returned=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RETURN role=party_$role roster=([A-F0-9,]+) moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)")
    $expect=if($role -eq 'A'){11}else{17}
    if ($manifest.twoStrikes) {
        $secondAP=if($manifest.rangedTurn){'6'}else{'1'}
        if ($manifest.bothMove) {
            $step=[regex]::Matches($text,"COOP_QA_CAMPAIGN_GUEST_STEP_APPLIED role=party_$role to=12,17 ap=(\d+):(\d+) fat=(\d+):(\d+)")
            if ($step.Count -ne 1 -or [int]$step[0].Groups[1].Value -le [int]$step[0].Groups[2].Value -or
                [int]$step[0].Groups[3].Value -ge [int]$step[0].Groups[4].Value) { throw "$role did not see authentic costs for the guest move" }
            $secondAP=[string]([int]$step[0].Groups[2].Value-3)
        }
        $strikes=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_ATTACK role=party_$role hpBefore=(\d+) hpAfter=(\d+) apAfter=(\d+) strike=([12])")
        if ($strikes.Count -ne 2 -or $strikes[0].Groups[4].Value -ne '1' -or
            $strikes[1].Groups[4].Value -ne '2' -or $strikes[0].Groups[1].Value -ne '50' -or
            [int]$strikes[0].Groups[2].Value -le 0 -or [int]$strikes[0].Groups[2].Value -ge 50 -or
            $strikes[0].Groups[2].Value -cne $strikes[1].Groups[1].Value -or
            $strikes[0].Groups[3].Value -ne '5' -or $strikes[1].Groups[3].Value -ne $secondAP -or
            $strikes[1].Groups[2].Value -ne '0') { throw "$role did not deliver two distinct chained attacks" }
        $attacks[$role]=$strikes[0].Groups[2].Value
        $attackOK=$true
    } else {
        $attackOK=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_ATTACK role=party_$role hpBefore=1 hpAfter=0 apAfter=5").Count -eq 1
    }
    if ($restored.Count -ne 1 -or $returned.Count -ne 1 -or !$attackOK -or
        [regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$role survivors=6").Count -ne 1 -or
        [regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_RESULT_CONFIRMED role=party_$role").Count -ne 1 -or
        $returned[0].Groups[1].Value -cne $restored[0].Groups[1].Value -or
        [int]$returned[0].Groups[2].Value -ne [int]$restored[0].Groups[2].Value -or
        [int]$returned[0].Groups[3].Value -ne $expect -or
        [int]$returned[0].Groups[4].Value -ne ([int]$returned[0].Groups[2].Value + $expect)) {
        throw "$role did not win and return with the same private roster and the fixture reward"
    }
    $save=Join-Path $base "savegames\bbcoop_qa_campaign_result_$role.sav"
    if (!(Test-Path -LiteralPath $save) -or (Get-Item -LiteralPath $save).Length -le 0) {
        throw "$role result save missing"
    }
    $hash[$role]=(Get-FileHash -LiteralPath $save).Hash
    "$role campaign money after=$($returned[0].Groups[4].Value) reward=$expect"
}
if ($manifest.twoStrikes -and $attacks.A -cne $attacks.B) { throw 'Clients disagree about the nonlethal attack' }
if ($hash.A -eq $hash.B) { throw 'Independent result saves were unexpectedly identical' }
'Campaign result and return QA passed: matching battle, distinct rewards, both back in the world with separate saves'
