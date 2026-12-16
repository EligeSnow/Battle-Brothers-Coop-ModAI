[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$HostLog,
    [Parameter(Mandatory=$true)][string]$GuestLog
)
$ErrorActionPreference='Stop'
function Read-Receipt([string]$Path,[string]$Role) {
    $text=Get-Content -Raw -LiteralPath $Path
    if($text -match 'BB_QA_RETREAT_\w+_ALLOWED|Script Error'){throw "Retreat admission failed on $Role"}
    $seen=[regex]::Matches($text,"COOP_QA_RETREAT_ADMISSION_PASS role=party_$Role (RETREAT1;[^<]+edge=west)(?=<)")
    if($seen.Count -ne 1){throw "Missing or duplicate retreat evidence on $Role"}
    $seen[0].Groups[1].Value
}
$hostReceipt=Read-Receipt $HostLog 'A'
$guestReceipt=Read-Receipt $GuestLog 'B'
if($hostReceipt -cne $guestReceipt){throw 'Retreat receipt differs between clients'}
'BB_RETREAT_ADMISSION_RECEIPT=PASS'
