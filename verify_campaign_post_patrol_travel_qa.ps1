[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.postPatrolTravel) {throw 'Expected post-patrol travel.'}
& (Join-Path $PSScriptRoot 'verify_campaign_shared_patrol_qa.ps1') $RunDirectory

foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $from=if($role -eq 'A'){122}else{124}
    $local=if($role -eq 'A'){125}else{121}
    $remote=if($role -eq 'A'){121}else{125}
    $settled=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RETURN role=party_$role")
    $marker=[regex]::Matches($text,"COOP_QA_CAMPAIGN_POST_PATROL_REMOTE role=party_$role at=$from,-4 entity=(\d+)")
    $end=[regex]::Matches($text,"COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=party_$role local=$local,-4 remote=$remote,-4 entity=(\d+) phase=WORLD")
    if ($settled.Count -ne 1 -or $marker.Count -ne 1 -or $end.Count -ne 1 -or
        $settled[0].Index -ge $marker[0].Index -or $marker[0].Index -ge $end[0].Index -or
        $marker[0].Groups[1].Value -cne $end[0].Groups[1].Value) {
        throw "$role did not see its partner and continue travelling after its one committed battle."
    }
    "$role kept the last committed save and saw its partner move to $remote,-4."
}
'BB_POST_PATROL_TRAVEL=PASS'
