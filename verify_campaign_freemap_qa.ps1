[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -Raw -LiteralPath (Join-Path $RunDirectory 'manifest.json')|ConvertFrom-Json
if (!$m.freeMapDemo -or !$m.freeMapAutoRoute -or @($m.pids).Count -ne 2) {throw 'Expected an isolated free-map route regression.'}
foreach($s in 'A','B') {
    $l=Get-Content -Raw -LiteralPath (Join-Path $RunDirectory "$s\profile\Documents\Battle Brothers\log.html")
    $first=if($s -eq 'A'){124}else{122}
    $second=if($s -eq 'A'){125}else{121}
    $other=if($s -eq 'A'){121}else{125}
    $ready=[regex]::Matches($l,"COOP_QA_FREE_MAP_READY role=party_$s(?=<)")
    $routes=[regex]::Matches($l,"COOP_QA_FREE_MAP_ROUTE role=party_$s target=(\d+),-4(?=<)")
    $arrivals=[regex]::Matches($l,"COOP_QA_FREE_MAP_ARRIVED role=party_$s at=(\d+),-4(?=<)")
    $remote=[regex]::Matches($l,"COOP_QA_FREE_MAP_REMOTE role=party_$s at=$other,-4(?=<)")
    $pass=[regex]::Matches($l,"COOP_QA_FREE_MAP_PASS role=party_$s own=$second,-4 remote=$other,-4(?=<)")
    if ($ready.Count -ne 1 -or $routes.Count -ne 2 -or $arrivals.Count -ne 2 -or $remote.Count -ne 1 -or $pass.Count -ne 1 -or
        $ready[0].Index -ge $routes[0].Index -or $routes[0].Index -ge $arrivals[0].Index -or
        $arrivals[0].Index -ge $routes[1].Index -or $routes[1].Index -ge $arrivals[1].Index -or
        $arrivals[1].Index -ge $pass[0].Index -or $remote[0].Index -ge $pass[0].Index -or
        $routes[0].Groups[1].Value -ne $first -or $arrivals[0].Groups[1].Value -ne $first -or
        $routes[1].Groups[1].Value -ne $second -or $arrivals[1].Groups[1].Value -ne $second -or
        $l -match 'COOP_QA_BOOTSTRAP_FAILED|Script Error|COOP_QA_CAMPAIGN_TACTICAL_VICTORY|COOP_QA_CAMPAIGN_RETURN role=') {
        throw "$s did not independently choose two test destinations and see its partner."
    }
}
'BB_FREE_MAP_TWO_CLIENTS=PASS two route changes; no attack or campaign result'
