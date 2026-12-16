[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.variableRoster) { throw 'Expected an asymmetric-roster campaign run.' }
$witnesses=@{}; $saves=@{}; $aCount=if($m.expandHostRoster){4}else{3}; $total=$aCount+4
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $mine=if($role -eq 'A'){$aCount}else{4}
    $other=if($role -eq 'A'){4}else{$aCount}
    $enemy=if($role -eq 'A'){'B'}else{'A'}
    $audit=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ACTOR_AUDIT role=party_$role count=$mine callbackBytes=\d+ nameHex=([A-F0-9,]+)")
    $received=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_RECEIVED role=party_$role from=party_$enemy count=$other nameHex=([A-F0-9,]+)")
    $active=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_LOCAL role=party_$role fighters=$total active=party_A:1 witness=([^<]+)")
    $results=[regex]::Matches($text,"COOP_QA_CAMPAIGN_RETURN role=party_$role roster=([A-F0-9,]+) moneyBefore=(\d+) reward=(\d+) moneyAfter=(\d+)")
    $health=[regex]::Matches($text,"COOP_QA_CAMPAIGN_HEALTH_WITNESS role=party_$role report=([^<]+)")
    $applied=[regex]::Matches($text,"COOP_QA_CAMPAIGN_HEALTH_APPLIED role=party_$role beforeAfter=([0-9,:]+)")
    if ($text -match 'COOP_QA_BOOTSTRAP_FAILED|COOP_QA_CAMPAIGN_TACTICAL_FAILED|Script Error' -or
        $audit.Count -ne 1 -or $received.Count -ne 1 -or $active.Count -ne 1 -or $results.Count -ne 1 -or
        $health.Count -ne 1 -or $applied.Count -ne 1 -or
        ($audit[0].Groups[1].Value -split ',').Count -ne $mine -or
        ($received[0].Groups[1].Value -split ',').Count -ne $other -or
        ($results[0].Groups[1].Value -split ',').Count -ne $mine -or
        ($applied[0].Groups[1].Value -split ',').Count -ne $mine -or
        $text -notmatch "COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$role survivors=$total" -or
        $text -notmatch "COOP_QA_CAMPAIGN_NATIVE_LOOT_APPLIED role=party_$role") {
        throw "$role did not see and preserve its audited asymmetric roster."
    }
    $w=$active[0].Groups[1].Value
    if ([regex]::Matches($w,";party_A:[1-$aCount],").Count -ne $aCount -or
        [regex]::Matches($w,';party_B:[1-4],').Count -ne 4 -or
        $w -notmatch ';party_B:4,51412D47756573742D34' -or
        $health[0].Groups[1].Value -notmatch ';party_B:4,') {
        throw "$role did not deploy and settle the fourth guest brother."
    }
    if ($m.expandHostRoster -and (
        $w -notmatch ';party_A:4,51412D486F73742D34' -or
        $health[0].Groups[1].Value -notmatch ';party_A:4,' -or
        ($role -eq 'A' -and $text -notmatch 'COOP_QA_CAMPAIGN_ROSTER_EXPANDED role=party_A roster=3:4'))) {
        throw "$role did not see the expanded host roster and settle its new brother."
    }
    $witnesses[$role]=$w
    $save=Join-Path $base "savegames\bbcoop_qa_campaign_result_$role.sav"
    $saves[$role]=(Get-FileHash -LiteralPath $save).Hash
    "$role saw its $mine brothers and received its own verified award."
}
if ($witnesses.A -cne $witnesses.B -or $saves.A -ceq $saves.B) {
    throw 'The clients disagreed about the seven fighters or did not keep separate saves.'
}
"Campaign variable-roster QA passed: $aCount host brothers, four guest brothers, one common battle, separate settlements."
