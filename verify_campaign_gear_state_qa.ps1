[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_independent_travel_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.gearState) { throw 'Expected an RM2 gear-state run' }
$from=Get-Content -LiteralPath (Join-Path $RunDirectory 'B\profile\Documents\Battle Brothers\log.html') -Raw
$source=[regex]::Matches($from,'COOP_QA_CAMPAIGN_GEAR_SOURCE role=party_B armor=(\d+):(\d+) bolts=(\d+):(\d+)')
if ($source.Count -ne 1 -or
    [int]$source[0].Groups[2].Value - [int]$source[0].Groups[1].Value -ne 6 -or
    [int]$source[0].Groups[4].Value - [int]$source[0].Groups[3].Value -ne 2) {
    throw 'Expected one known loss of armor condition and two missing bolts in the source roster'
}
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $kit=[regex]::Matches($log,'COOP_QA_CAMPAIGN_KIT slot=party_B:3 expected=([0-9,:-]+) measured=([0-9,:-]+)')
    if ($kit.Count -ne 1 -or $kit[0].Groups[1].Value -cne $kit[0].Groups[2].Value) { throw "$role projected a different starter kit" }
    $armor=$null
    $ammo=$null
    foreach ($item in $kit[0].Groups[2].Value -split ',') {
        $fields=$item -split ':'
        if ($fields.Count -ne 6) { throw "$role did not see full RM2 item state" }
        if ($fields[0] -eq '2') { $armor=$fields }
        if ($fields[0] -eq '5') { $ammo=$fields }
    }
    if ($null -eq $armor -or $null -eq $ammo -or
        [int]$armor[2] -ne 100*[int]$source[0].Groups[1].Value -or
        [int]$armor[3] -ne 100*[int]$source[0].Groups[2].Value -or
        [int]$ammo[4] -ne [int]$source[0].Groups[3].Value -or
        [int]$ammo[5] -ne [int]$source[0].Groups[4].Value) {
        throw "$role did not initialize real worn armor and incomplete ammunition"
    }
}
'Campaign gear-state QA passed: both tactical engines matched the exact worn armor and the partial bolt count from the guest campaign.'
