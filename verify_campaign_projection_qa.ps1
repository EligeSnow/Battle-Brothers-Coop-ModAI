[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$RunDirectory, [switch]$StarterKit)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_wire_import_qa.ps1') $RunDirectory

$keys=@()
foreach ($owner in 'A','B') {
    foreach ($slot in 1..3) { $keys += "party_$($owner):$slot" }
}
$both=@{}
foreach ($role in 'A','B') {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $vital=[regex]::Matches($log,'COOP_QA_CAMPAIGN_VITALS slot=(party_[AB]:[1-3]) expected=(\d+(?:,\d+){4}) measured=(\d+(?:,\d+){4})')
    $kit=[regex]::Matches($log,'COOP_QA_CAMPAIGN_KIT slot=(party_[AB]:[1-3]) expected=([0-9,:-]*) measured=([0-9,:-]*)')
    if ($vital.Count -ne 6 -or ($StarterKit -and $kit.Count -ne 6) -or
        $log -match 'COOP_QA_CAMPAIGN_VITALS_(MISMATCH|MAXIMA)|starter-kit-not-exact') {
        throw "$role did not report all expected live campaign projections"
    }
    $byKey=@{}
    foreach ($key in $keys) {
        $vs=@($vital | Where-Object { $_.Groups[1].Value -ceq $key })
        $ks=@($kit | Where-Object { $_.Groups[1].Value -ceq $key })
        if ($vs.Count -ne 1 -or $vs[0].Groups[2].Value -cne $vs[0].Groups[3].Value -or
            ($StarterKit -and ($ks.Count -ne 1 -or $ks[0].Groups[2].Value -cne $ks[0].Groups[3].Value))) {
            throw "$role $key reported a duplicate or mismatched projection"
        }
        $values=$vs[0].Groups[3].Value
        if ($key -ceq 'party_B:3') {
            $fields=$values -split ','
            if (([int]$fields[1] - [int]$fields[0]) -ne 7) { throw 'Fixture did not preserve the injured guest actor' }
        }
        if ($StarterKit) { $values += '|' + $ks[0].Groups[3].Value }
        $byKey[$key]=$values
    }
    if ($StarterKit) {
        $kits=@($kit | ForEach-Object {$_.Groups[3].Value} | Sort-Object -Unique)
        if ($kits.Count -lt 3) { throw "$role did not see distinct inventory layouts" }
    }
    $both[$role]=$byKey
}
foreach ($key in $keys) {
    if ($both.A[$key] -cne $both.B[$key]) { throw "Clients diverged about $key" }
}
if ($StarterKit) {
    'Campaign kit QA passed: six fighters with identical item-class and slot lists, including bag and ammunition where present.'
}
'Campaign vitals QA passed: exact starting health and limits for six actors on both clients, including the wounded guest.'
