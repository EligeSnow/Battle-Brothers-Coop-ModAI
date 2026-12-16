[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_ranged_turn_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.worldOpponent) { throw 'Expected a battle traced to one authoritative world party.' }
$logs=@{}
foreach ($role in @('A','B')) {
    $logs[$role]=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
}
$created=[regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_WORLD_OPPONENT_CREATED id=(\d+) faction=(\d+) troop=bandit_thug')
if($created.Count -ne 1 -or $logs.B -match 'COOP_QA_CAMPAIGN_WORLD_OPPONENT_CREATED') {
    throw 'Only the host should create the native world opponent.'
}
$id=$created[0].Groups[1].Value
$seen=[regex]::Matches($logs.B,"COOP_QA_CAMPAIGN_WORLD_OPPONENT_SEEN host=$id local=\d+ troop=bandit_thug")
$retired=[regex]::Matches($logs.A,"COOP_QA_CAMPAIGN_WORLD_OPPONENT_RETIRED host=$id")
if ($seen.Count -ne 1 -or $retired.Count -ne 1 -or
    $retired[0].Index -lt $logs.A.IndexOf('COOP_QA_CAMPAIGN_TACTICAL_RESULT_CONFIRMED', [StringComparison]::Ordinal) -or
    $retired[0].Index -gt $logs.A.IndexOf('COOP_QA_CAMPAIGN_RETURN role=party_A', [StringComparison]::Ordinal) -or
    $logs.B -match 'COOP_QA_CAMPAIGN_WORLD_OPPONENT_RETIRED') {
    throw 'The guest did not see the host ID or retirement did not occur on the host after agreement.'
}
foreach ($role in @('A','B')) {
    $text=$logs[$role]
    $commit=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_OPPONENT_COMMITTED role=party_$role host=$id")
    $tactic=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_OPPONENT_IN_TACTICAL host=$id troop=bandit_thug")
    if ($commit.Count -ne 1 -or $tactic.Count -ne 1 -or
       $tactic[0].Index -lt $commit[0].Index) { throw "$role fought an unconfirmed map opponent." }
}
"Campaign world opponent QA passed: native host party $id, guest representation, exact shared tactical source, retirement after agreed victory."
