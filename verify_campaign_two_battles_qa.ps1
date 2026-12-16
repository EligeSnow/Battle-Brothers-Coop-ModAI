[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.twoBattles -or @($m.pids).Count -ne 2) { throw 'Expected one two-battle session.' }
$logs=@{}
$outcomes=@{}
$saves=@{}
foreach ($role in @('A','B')) {
    $data=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $data 'log.html') -Raw
    $logs[$role]=$text
    if ($text -match 'COOP_QA_BOOTSTRAP_FAILED|COOP_QA_CAMPAIGN_TACTICAL_FAILED|Script Error') {
        throw "$role reported failed series logic"
    }
    $result=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RETURN role=party_$role roster=([A-F0-9,]+) moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+) battle=(\d+) source=(\d+) stage=([12])")
    $next=[regex]::Matches($text,"COOP_QA_CAMPAIGN_SERIES_NEXT role=party_$role battle=309003 money=(\d+)")
    $phase=[regex]::Matches($text,"COOP_QA_CAMPAIGN_SERIES_PHASE role=party_$role battle=309003 tick=2 snapshot=(W1;[^<]+)")
    $health=[regex]::Matches($text,"COOP_QA_CAMPAIGN_HEALTH_WITNESS role=party_$role report=([^<]+)")
    $gears=[regex]::Matches($text,"COOP_QA_CAMPAIGN_GEAR_APPLIED role=party_$role armorLoss100=\d+ kit=([^<]+)")
    if ($result.Count -ne 2 -or $next.Count -ne 1 -or $phase.Count -ne 1 -or
        $result[0].Groups[5].Value -ne '309002' -or $result[1].Groups[5].Value -ne '309003' -or
        $result[0].Groups[6].Value -ceq $result[1].Groups[6].Value -or
        $result[0].Groups[7].Value -ne '1' -or $result[1].Groups[7].Value -ne '2' -or
        $result[0].Groups[1].Value -cne $result[1].Groups[1].Value -or
        $result[0].Groups[4].Value -cne $result[1].Groups[2].Value -or
        $result[0].Groups[4].Value -cne $next[0].Groups[1].Value -or
        [int]$result[1].Groups[4].Value -ne ([int]$result[1].Groups[2].Value+[int]$result[1].Groups[3].Value) -or
        !$phase[0].Groups[1].Value.EndsWith(';tick=2') -or
        $result[0].Index -gt $next[0].Index -or $next[0].Index -gt $phase[0].Index -or $phase[0].Index -gt $result[1].Index -or
        $health.Count -ne 2 -or $gears.Count -ne 2) {
        throw "$role did not carry its private state through two separately agreed encounters."
    }
    $initial=[regex]::Matches($health[0].Groups[1].Value,";party_$($role):([1-3]),-?\d+,(\d+),\d+")
    if ($initial.Count -ne 3) { throw "$role did not settle six-slot health." }
    for ($i=1;$i -le 3;$i++) {
        $started=[regex]::Matches($text,"COOP_QA_CAMPAIGN_VITALS slot=party_$($role):$i expected=(\d+),")
        if ($started.Count -ne 2 -or $started[1].Groups[1].Value -ne $initial[$i-1].Groups[2].Value) {
            throw "$role actor $i did not start the second fight with its prior health."
        }
        $items=[regex]::Matches($text,"COOP_QA_CAMPAIGN_KIT slot=party_$($role):$i expected=([0-9,:+-]*) measured=")
        $from=$gears[0].Groups[1].Value -split '\|'
        if ($items.Count -ne 2 -or $items[1].Groups[1].Value -cne $from[$i-1]) {
            throw "$role actor $i did not take its own post-battle equipment to the second fight."
        }
    }
    $a=Join-Path $data "savegames\bbcoop_qa_campaign_result_$role.sav"
    $b=Join-Path $data "savegames\bbcoop_qa_campaign_result2_$role.sav"
    $saves[$role]=@((Get-FileHash -LiteralPath $a).Hash,(Get-FileHash -LiteralPath $b).Hash)
    if ($saves[$role][0] -ceq $saves[$role][1]) { throw "$role did not publish two different isolated saves." }
    $outcomes[$role]=($result | ForEach-Object {$_.Groups[6].Value}) -join ','
    "$($role): battles 309002 / 309003, private money $($result[0].Groups[4].Value) -> $($result[1].Groups[4].Value)"
}
if ($outcomes.A -cne $outcomes.B -or $saves.A[0] -ceq $saves.B[0] -or $saves.A[1] -ceq $saves.B[1]) {
    throw 'Peers disagreed on which two opponents fought, or did not maintain private role saves.'
}
'Campaign series QA passed: two real opponents, persistent private health and equipment, one network session.'
