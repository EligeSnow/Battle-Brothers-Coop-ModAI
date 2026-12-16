[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$HostLog,
    [Parameter(Mandatory=$true)][string]$GuestLog
)
$ErrorActionPreference='Stop'
function Read-Witness([string]$Text,[string]$Role,[string]$Pattern,[int]$Count) {
    $rows=@([regex]::Matches($Text,$Pattern) | ForEach-Object {$_.Groups[1].Value})
    if($rows.Count -ne $Count){throw "Unexpected quantity of battle evidence for role $Role"}
    $rows -join "`n"
}
function Get-Parity([string]$Path,[string]$Role) {
    $t=Get-Content -Raw -LiteralPath $Path
    if($t -notmatch "COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$Role " -or
       $t -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|Script Error'){throw "No completed battle for role $Role"}
    [ordered]@{
        terrain=Read-Witness $t $Role "COOP_QA_CAMPAIGN_TERRAIN role=party_$Role (map=[^<]+)" 1
        encounter=Read-Witness $t $Role 'COOP_QA_CAMPAIGN_WORLD_OPPONENT_IN_TACTICAL (host=\d+ troop=[^<]+)' 1
        enemyTurn=Read-Witness $t $Role "COOP_QA_CAMPAIGN_ENEMY_ACTION role=party_$Role ([^<]+)" 1
        damage=Read-Witness $t $Role "COOP_QA_CAMPAIGN_TACTICAL_ATTACK role=party_$Role ([^<]+)" 2
    }
}
$hostEvidence=Get-Parity $HostLog 'A'
$guestEvidence=Get-Parity $GuestLog 'B'
foreach($key in $hostEvidence.Keys){
    if($hostEvidence[$key] -cne $guestEvidence[$key]){throw "Battle differs between clients: $key"}
}
'BB_ENEMY_PARITY=PASS'
