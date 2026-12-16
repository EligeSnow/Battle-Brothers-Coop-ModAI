param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_private_roster_qa.ps1') $RunDirectory
$own=@{}
$remote=@{}
foreach ($role in 'A','B') {
    $file=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html"
    $text=Get-Content -LiteralPath $file -Raw
    $other=if ($role -eq 'A') {'B'} else {'A'}
    $audit=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ACTOR_AUDIT role=party_$role count=3 callbackBytes=(\d+) nameHex=([A-F0-9,]+)")
    $received=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_RECEIVED role=party_$role from=party_$other count=3 nameHex=([A-F0-9,]+)")
    if ($audit.Count -ne 1 -or $received.Count -ne 1 -or [int]$audit[0].Groups[1].Value -le 0 -or
        [regex]::Matches($text,"COOP_QA_BOOTSTRAP_ROSTER_PUBLISHED role=party_$role").Count -ne 1) {
        throw "$role did not deliver an audited roster and receive the opposite roster"
    }
    $own[$role]=$audit[0].Groups[2].Value
    $remote[$role]=$received[0].Groups[1].Value
}
if ($own.A -ceq $own.B -or $own.A -cne $remote.B -or $own.B -cne $remote.A) {
    throw 'The clients did not receive exactly the other distinct roster'
}
'Campaign roster exchange QA passed: each client received the other three manifest entries and locally audited its real actor callbacks'
