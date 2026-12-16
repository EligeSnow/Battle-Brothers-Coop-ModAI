param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build\qa-runs\'
$run=(Resolve-Path -LiteralPath $RunDirectory).ProviderPath
if (!$run.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)) { throw 'Bootstrap run must be isolated' }
$m=Get-Content -LiteralPath (Join-Path $run 'manifest.json') -Raw | ConvertFrom-Json
$old=(Resolve-Path -LiteralPath $m.sourceRun).ProviderPath
if (!$old.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or $m.run -ne $run -or
    $old -eq $run) { throw 'Bootstrap QA manifest mismatch' }
$from=Join-Path $old 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
$hash=(Get-FileHash -LiteralPath $from).Hash
$count=@{}
$gold=@{}
foreach ($role in 'A','B') {
    $base = "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $run "$base\log.html") -Raw
    $loaded=[regex]::Matches($text,"COOP_QA_BOOTSTRAP_LOADED role=party_$role count=(\d+) money=(\d+)")
    $staged=Join-Path $run "$base\savegames\bbcoop_qa_roundtrip_$role.sav"
    if ($loaded.Count -ne 1 -or $text -match 'COOP_QA_BOOTSTRAP_FAILED|Script Error|COOP_QA_CAMPAIGN_REQUESTED' -or
        (Get-FileHash -LiteralPath $staged).Hash -ne $hash) { throw "$role did not load the same authoritative QA bytes" }
    $count[$role]=[int]$loaded[0].Groups[1].Value
    $gold[$role]=[int]$loaded[0].Groups[2].Value
    if ($role -eq 'A') {
        $done=[regex]::Matches($text,'COOP_QA_BOOTSTRAP_HOST_CONFIRMED frames=(\d+) money=(\d+)')
        if ($done.Count -ne 1 -or [int]$done[0].Groups[2].Value -ne $gold[$role] -or
            [int]$done[0].Groups[1].Value -ne ([int][Math]::Ceiling($count[$role]/16.0)+1)) {
            throw 'Host did not deliver the complete witness or its private assets changed'
        }
    } else {
        $done=[regex]::Matches($text,'COOP_QA_BOOTSTRAP_GUEST_MATCHED count=(\d+) moneyBefore=(\d+) moneyAfter=(\d+)')
        if ($done.Count -ne 1 -or [int]$done[0].Groups[1].Value -ne $count[$role] -or
            [int]$done[0].Groups[2].Value -ne $gold[$role] -or
            [int]$done[0].Groups[3].Value -ne ($gold[$role]+97)) {
            throw 'Guest did not strictly match the host map and keep private assets'
        }
    }
}
if ($count.A -ne $count.B -or $count.A -lt 100 -or $gold.A -ne $gold.B) {
    throw 'The clients did not start from the same world and asset baseline'
}
"Host-image bootstrap QA passed: $($count.A) exact static identities, host money $($gold.A), guest money $($gold.B+97)"
