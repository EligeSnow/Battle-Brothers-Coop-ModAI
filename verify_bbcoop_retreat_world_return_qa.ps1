[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$HostLog,[Parameter(Mandatory=$true)][string]$GuestLog)
$ErrorActionPreference='Stop'
$a=Get-Content -Raw -LiteralPath $HostLog
$b=Get-Content -Raw -LiteralPath $GuestLog
if($a -match 'Script Error' -or $b -match 'Script Error'){throw 'Engine error during asymmetric retreat'}
if([regex]::Matches($a,'COOP_QA_RETREAT_HOST_STILL_IN_BATTLE(?=<)').Count -ne 1 -or
   [regex]::Matches($b,'COOP_QA_RETREAT_WORLD_RETURN role=party_B survivors=4 moneyBefore=(\d+) moneyAfter=\1(?=<)').Count -ne 1){
    throw 'No unique evidence of unchanged host combat and reward-free guest return'
}
if($a -match 'COOP_QA_RETREAT_WORLD_RETURN' -or ($a+$b) -match 'COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED|COOP_QA_CAMPAIGN_WORLD_OPPONENT_RETIRED'){
    throw 'The retreat incorrectly closed the host battle or applied victory'
}
'BB_RETREAT_WORLD_RETURN_RECEIPTS=PASS'
