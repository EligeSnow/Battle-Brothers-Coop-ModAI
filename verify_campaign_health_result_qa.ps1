[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$RunDirectory)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_projection_qa.ps1') $RunDirectory -StarterKit
$manifest=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
$reports=@{}
foreach ($role in 'A','B') {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $w=[regex]::Matches($log,"COOP_QA_CAMPAIGN_HEALTH_WITNESS role=party_$role report=([^<]+)")
    $a=[regex]::Matches($log,"COOP_QA_CAMPAIGN_HEALTH_APPLIED role=party_$role beforeAfter=(\d+:\d+(?:,\d+:\d+){2})")
    if ($w.Count -ne 1 -or $a.Count -ne 1 -or $a[0].Index -lt $w[0].Index -or
        $a[0].Index -gt $log.IndexOf("COOP_QA_CAMPAIGN_RETURN role=party_$role", [StringComparison]::Ordinal)) {
        throw "$role did not settle exact health before saving"
    }
    $p=[regex]::Matches($w[0].Groups[1].Value,";party_$($role):([1-3]),-?\d+,(\d+),(\d+)")
    if ($p.Count -ne 3) { throw "$role committed an incomplete health witness" }
    $applied=$a[0].Groups[1].Value -split ','
    for ($i=0;$i -lt 3;$i++) {
        $health=$applied[$i] -split ':'
        $expected=if ($role -eq 'B' -and $i -eq 2) {3} else {0}
        $loss=([int]$health[0])-([int]$health[1])
        $wrongLoss=if($manifest.enemyTurn){$loss -lt $expected}else{$loss -ne $expected}
        if ([int]$p[$i].Groups[1].Value -ne ($i+1) -or
            [int]$p[$i].Groups[2].Value -ne [int]$health[1] -or $wrongLoss) {
            throw "$role did not apply only its committed campaign health"
        }
    }
    $reports[$role]=$w[0].Groups[1].Value
}
if ($reports.A -cne $reports.B) { throw 'Peers agreed to different health result lists' }
'Campaign health QA passed: identical authenticated health witnesses, one guest-only change, distinct local saves.'
