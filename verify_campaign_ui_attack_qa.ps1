param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_result_return_qa.ps1') $RunDirectory
$manifest=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
$presses=if($manifest.twoStrikes){2}else{1}; $steps=@{}; $owner=if($manifest.guestFinish){'B'}else{'A'}
foreach ($role in 'A','B') {
    $file=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html"
    $text=Get-Content -LiteralPath $file -Raw
    $press=[regex]::Matches($text,"COOP_QA_CAMPAIGN_UI_ATTACK_PRESSED role=party_$role").Count
    $queued=[regex]::Matches($text,"COOP_QA_CAMPAIGN_UI_ATTACK_QUEUED role=party_$role").Count
    $expected=if($role -eq $owner){$presses}else{0}
    if ($manifest.guestFinish) {
        $turnIntent=[regex]::Matches($text,"COOP_QA_CAMPAIGN_HANDOFF_QUEUED role=party_$role").Count
        $expectedTurn=if($role -eq 'A'){1}else{0}
        $attackTrace=if($role -eq 'A'){'COOP_QA_CAMPAIGN_GUEST_ATTACK_ADMITTED'}else{'COOP_QA_CAMPAIGN_GUEST_ATTACK_REQUESTED'}
        $epoch=if($manifest.enemyTurn){3}else{2}
        $handoff=if($manifest.enemyTurn){'ai'}else{'party_B'}
        if ($manifest.rangedTurn) {
            $rangedIntent=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RANGED_HANDOFF_QUEUED role=party_$role").Count
            $required=if($role -eq 'B'){1}else{0}
            if ($rangedIntent -ne $required -or [regex]::Matches($text,"$attackTrace epoch=4 slot=3").Count -ne 1) {
                throw "$role did not see exactly one guest-controlled transition to the ranged actor"
            }
        }
        $firstSlotPresses=if($manifest.rangedTurn){1}else{$presses}
        if ($turnIntent -ne $expectedTurn -or
            [regex]::Matches($text,"COOP_QA_CAMPAIGN_HANDOFF_APPLIED role=party_$role owner=$handoff slot=1 epoch=2").Count -ne 1 -or
            [regex]::Matches($text,"$attackTrace epoch=$epoch slot=1").Count -ne $firstSlotPresses) {
            throw "$role did not transition from host control to an authenticated guest attack"
        }
    }
    if ($manifest.hostStep) {
        $expectedCell=if($manifest.alternateMove){'9,15'}else{'10,14'}
        $stepTrace=[regex]::Matches($text,"COOP_QA_CAMPAIGN_STEP_APPLIED role=party_$role to=(\d+,\d+) ap=(\d+):(\d+) fat=(\d+):(\d+)")
        $stepIntent=[regex]::Matches($text,"COOP_QA_CAMPAIGN_STEP_QUEUED role=party_$role").Count
        if ($stepTrace.Count -ne 1 -or $stepIntent -ne $expectedTurn -or
            $stepTrace[0].Groups[1].Value -ne $expectedCell -or
            [int]$stepTrace[0].Groups[2].Value -le [int]$stepTrace[0].Groups[3].Value -or
            [int]$stepTrace[0].Groups[4].Value -ge [int]$stepTrace[0].Groups[5].Value -or
            $stepTrace[0].Index -gt $text.IndexOf('COOP_QA_CAMPAIGN_HANDOFF_PRESSED', [StringComparison]::Ordinal)) {
            throw "$role did not see exactly one successful host-originated move before handoff"
        }
        $steps[$role]=($stepTrace[0].Groups | Select-Object -Skip 1 -ExpandProperty Value) -join ','
        if ($manifest.moveReceipt) {
            $ack=if($role -eq 'A'){'COOP_QA_CAMPAIGN_STEP_RECEIPT_VERIFIED'}else{'COOP_QA_CAMPAIGN_STEP_RECEIPT_SENT'}
            $at=$text.IndexOf($ack, [StringComparison]::Ordinal)
            if ($at -lt $stepTrace[0].Index -or
                $at -ge $text.IndexOf('COOP_QA_CAMPAIGN_HANDOFF_PRESSED', [StringComparison]::Ordinal)) {
                throw "$role did not settle the executed move before handing off"
            }
        }
    }
    if($press -ne $presses -or $queued -ne $expected){throw "$role ordinary attack confirmation ownership was not enforced"}
}
if ($manifest.hostStep -and $steps.A -cne $steps.B) { throw 'Both engines applied different tile, AP or fatigue changes' }
'Campaign attack input QA passed: both clients exercised the attack confirmation; only the owner queued the action'
