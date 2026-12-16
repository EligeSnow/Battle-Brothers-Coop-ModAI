[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$HostLog,[Parameter(Mandatory=$true)][string]$GuestLog)
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_bbcoop_retreat_world_return_qa.ps1') -HostLog $HostLog -GuestLog $GuestLog
$a=Get-Content -Raw -LiteralPath $HostLog
$b=Get-Content -Raw -LiteralPath $GuestLog
if([regex]::Matches($a,'COOP_QA_RETREAT_HOST_SAW_GUEST_WALK_LINKED(?=<)').Count -ne 1 -or
   [regex]::Matches($b,'COOP_QA_RETREAT_GUEST_WALKED role=party_B phase=BATTLE(?=<)').Count -ne 1){
   throw 'No unique movement confirmation while the other client was in battle'
}
'BB_RETREAT_ASYMMETRIC_MOVE_RECEIPTS=PASS'
