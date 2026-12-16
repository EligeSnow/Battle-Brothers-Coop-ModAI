[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$HostLog,[Parameter(Mandatory=$true)][string]$GuestLog)
$ErrorActionPreference='Stop'
function Evidence([string]$Path,[string]$Role) {
    $text=Get-Content -Raw -LiteralPath $Path
    if($text -match 'Script Error|COOP_QA_CAMPAIGN_TACTICAL_FAILED'){throw "Engine error on role $Role"}
    $names=@('NATIVE_EDGE_STEP','NETWORK_COMMIT','NATIVE_REMOVAL_PASS','NEXT_TURN')
    $last=-1
    $proof=@{}
    foreach($name in $names){
        $m=[regex]::Matches($text,"COOP_QA_RETREAT_$name role=party_$Role(?<detail>[^<]*)(?=<)")
        if($m.Count -ne 1 -or $m[0].Index -le $last){throw "Missing, duplicate, or unordered $name on role $Role"}
        $last=$m[0].Index
        $proof[$name]=$m[0].Groups['detail'].Value.Trim()
    }
    if($proof.NATIVE_EDGE_STEP -notmatch '^ap=(\d+):(\d+)$' -or
       [int]$Matches[1] -le [int]$Matches[2] -or $proof.NEXT_TURN -cne 'owner=party_A' -or
       $proof.NATIVE_REMOVAL_PASS -notmatch '^RETREAT1;battle=\d+;epoch=\d+;company=party_B;slot=1;x=0;y=2;edge=west$'){
        throw "Unexpected retreat evidence on role $Role"
    }
    $proof.NATIVE_REMOVAL_PASS
}
$a=Evidence $HostLog 'A'
$b=Evidence $GuestLog 'B'
if($a -cne $b){throw 'Different completed retreat receipts'}
'BB_RETREAT_NETWORK_TURN_RECEIPTS=PASS'
