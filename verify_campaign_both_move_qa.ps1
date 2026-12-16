[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_opponent_offer_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.bothMove) { throw 'Expected the independent host and guest movement fixture.' }
$effects=@{}
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $press=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GUEST_STEP_PRESSED role=party_$role")
    $queued=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GUEST_STEP_QUEUED role=party_$role")
    $step=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GUEST_STEP_APPLIED role=party_$role to=(12,17) ap=(\d+):(\d+) fat=(\d+):(\d+)")
    $ack=if($role -eq 'A'){'COOP_QA_CAMPAIGN_GUEST_STEP_RECEIPT_VERIFIED'}else{'COOP_QA_CAMPAIGN_GUEST_STEP_RECEIPT_SENT'}
    $ackAt=$log.IndexOf($ack,[StringComparison]::Ordinal)
    $shoot=[regex]::Matches($log,'COOP_QA_CAMPAIGN_GUEST_ATTACK_(?:ADMITTED|REQUESTED) epoch=4 slot=3 strike=2')
    $expected=if($role -eq 'B'){1}else{0}
    if ($press.Count -ne 1 -or $queued.Count -ne $expected -or $step.Count -ne 1 -or $shoot.Count -ne 1 -or
        $press[0].Index -gt $step[0].Index -or $ackAt -lt $step[0].Index -or $shoot[0].Index -lt $ackAt -or
        [int]$step[0].Groups[2].Value -le [int]$step[0].Groups[3].Value -or
        [int]$step[0].Groups[4].Value -ge [int]$step[0].Groups[5].Value) {
        throw "$role did not settle the guest's owned movement before the shot."
    }
    $effects[$role]=($step[0].Groups | Select-Object -Skip 1 -ExpandProperty Value) -join ','
}
if($effects.A -cne $effects.B){throw 'Clients applied different costs or a different tile for the guest move.'}
"Campaign both-move QA passed: both saw the guest step, its costs, and the later shot ($($effects.A))."
