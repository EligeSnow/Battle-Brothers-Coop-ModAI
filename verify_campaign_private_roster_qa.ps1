param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_host_bootstrap_qa.ps1') $RunDirectory

$initial=@{}
$restored=@{}
$hash=@{}
foreach ($role in 'A','B') {
    $base = Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text = Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $before=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_INITIAL role=party_$role names=([A-F0-9,]+)")
    $saved=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_SAVED role=party_$role names=([A-F0-9,]+) money=(\d+)")
    $after=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_RESTORED role=party_$role names=([A-F0-9,]+) money=(\d+)")
    if ($before.Count -ne 1 -or $saved.Count -ne 1 -or $after.Count -ne 1 -or
        $saved[0].Groups[1].Value -cne $after[0].Groups[1].Value -or
        $saved[0].Groups[2].Value -ne $after[0].Groups[2].Value -or
        $text -notmatch "COOP_QA_BOOTSTRAP_ROSTER_MUTATED role=party_$role") {
        throw "$role did not preserve its own tested roster and money"
    }
    $initial[$role]=$before[0].Groups[1].Value
    $restored[$role]=$after[0].Groups[1].Value
    $savedFile=Join-Path $base "savegames\bbcoop_qa_bootstrap_$role.sav"
    if (!(Test-Path -LiteralPath $savedFile) -or (Get-Item -LiteralPath $savedFile).Length -le 0) {
        throw "$role did not create its separately named QA checkpoint"
    }
    $hash[$role]=(Get-FileHash -LiteralPath $savedFile).Hash
}
$guest=[string]::Join(',', (1..3 | ForEach-Object {[Convert]::ToHexString([Text.Encoding]::UTF8.GetBytes("QA-Guest-$_"))}))
if ($initial.A -cne $initial.B -or $restored.A -cne $initial.A -or
    $restored.B -cne $guest -or $restored.B -ceq $initial.B -or $hash.A -eq $hash.B) {
    throw 'Host and guest rosters did not remain distinct after loading the shared world image'
}
'Campaign private roster QA passed: strict common map, original host roster, three distinct fresh guest actors, separate save/load'
