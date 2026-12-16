[CmdletBinding()]
param()

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
$base=Join-Path $root 'campaign-result-rejoin-mod\scripts\states\main_menu_state.nut'
$set=Join-Path $PSScriptRoot 'set_bbcoop_checkpoint_menu_qa.ps1'
$temp=Join-Path $root ('qa-menu-stem-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
foreach($stem in @('bbcoop_qa_campaign_result','bbcoop_qa_campaign_result2','bbcoop_qa_campaign_journey')){
    $sample=Join-Path $temp ($stem+'.nut')
    Copy-Item -LiteralPath $base -Destination $sample
    & $set -Menu $sample -Stem $stem
    $s=[IO.File]::ReadAllText($sample)
    $exact='this.m.SelectedCampaignFileName = "'+$stem+'_" + (role == "party_A" ? "A" : "B");'
    if (([regex]::Matches($s,[regex]::Escape($exact))).Count -ne 1 -or
        $s.Contains('local stem = "CoopQAColdSeriesResult"')) {
        throw "The generated menu did not request the staged $stem save."
    }
}
$rejected=$false
try {
    & $set -Menu (Join-Path $temp 'bbcoop_qa_campaign_result.nut') -Stem 'bbcoop_qa_unknown'
} catch {$rejected=$true}
if (!$rejected) {throw 'Unknown menu checkpoint names must be rejected.'}
'BB_MENU_STEMS_NO_LAUNCH=PASS ordinary,second-battle,journey'
