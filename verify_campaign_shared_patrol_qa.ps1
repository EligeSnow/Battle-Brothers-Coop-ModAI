[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.sharedPatrol) {throw 'Expected a co-op patrol scenario.'}
& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory
$ids=@{}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $vote=[regex]::Matches($text,"COOP_QA_CAMPAIGN_OFFER_DECISION role=party_$role accept=true")
    $active=[regex]::Matches($text,"COOP_QA_CAMPAIGN_PATROL_ACTIVE role=party_$role proof=PATROL1;309002;(\d+);ACTIVE")
    $enter=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_ENTER role=party_$role")
    $loot=[regex]::Matches($text,"COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED role=party_$role")
    $done=[regex]::Matches($text,"COOP_QA_CAMPAIGN_PATROL_COMPLETE role=party_$role proof=PATROL1;309002;(\d+);COMPLETED extraReward=0")
    $saved=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RETURN role=party_$role roster=[A-F0-9,]+ moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)")
    $expectedShare=if($role -eq 'A'){11}else{17}
    if ($vote.Count -ne 1 -or $active.Count -ne 1 -or $enter.Count -ne 1 -or $loot.Count -ne 1 -or
        $done.Count -ne 1 -or $saved.Count -ne 1 -or
        $vote[0].Index -ge $active[0].Index -or $active[0].Index -ge $enter[0].Index -or
        $enter[0].Index -ge $loot[0].Index -or $loot[0].Index -ge $done[0].Index -or
        $done[0].Index -ge $saved[0].Index -or $active[0].Groups[1].Value -cne $done[0].Groups[1].Value -or
        [int]$saved[0].Groups[2].Value -ne $expectedShare -or
        [int]$saved[0].Groups[3].Value -ne ([int]$saved[0].Groups[1].Value+$expectedShare)) {
        throw "$role did not settle the same shared patrol it accepted."
    }
    $ids[$role]=$done[0].Groups[1].Value
}
if ($ids.A -cne $ids.B) {throw 'Roles completed different patrol objectives.'}
"BB_SHARED_PATROL=PASS objective=$($ids.A)"
