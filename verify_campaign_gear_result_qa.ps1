[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_gear_state_qa.ps1') $RunDirectory
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.gearResult) { throw 'Expected a gear settlement run' }
$reports=@{}
$loss=0
foreach ($role in @('A','B')) {
    $log=Get-Content -LiteralPath (Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html") -Raw
    $w=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GEAR_WITNESS role=party_$role report=([^<]+)")
    $a=[regex]::Matches($log,"COOP_QA_CAMPAIGN_GEAR_APPLIED role=party_$role armorLoss100=(\d+) kit=([0-9,:|+-]+)")
    if ($w.Count -ne 1 -or $a.Count -ne 1 -or $a[0].Index -lt $w[0].Index -or
        $a[0].Index -gt $log.IndexOf("COOP_QA_CAMPAIGN_RETURN role=party_$role", [StringComparison]::Ordinal)) {
        throw "$role did not settle equipment after agreement and before saving"
    }
    $mine=[regex]::Matches($w[0].Groups[1].Value,";party_$($role):[1-3]\|([0-9,:+-]*)")
    $expected=($mine | ForEach-Object {$_.Groups[1].Value}) -join '|'
    if ($mine.Count -ne 3 -or $expected -cne $a[0].Groups[2].Value) { throw "$role did not apply only its verified party gear" }
    $reports[$role]=$w[0].Groups[1].Value
    $loss+=[int]$a[0].Groups[1].Value
}
if ($reports.A -cne $reports.B -or $loss -le 0) { throw 'Both players did not agree on the real armor wear to save' }
"Campaign gear result QA passed: agreed post-combat inventory; actual total campaign armor wear = $($loss/100)."
