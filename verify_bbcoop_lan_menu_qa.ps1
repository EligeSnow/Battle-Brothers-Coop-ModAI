[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -Raw -LiteralPath (Join-Path $RunDirectory 'manifest.json') | ConvertFrom-Json
if (!$m.coopMenuDemo -or @($m.pids).Count -ne 2) {throw 'Expected two isolated LAN-menu roles.'}
if ($m.coopMenuAutoPress) {
    if ($m.agreeJourneyCheckpoint) {
        & (Join-Path $PSScriptRoot 'verify_campaign_journey_agreement_qa.ps1') $RunDirectory -RequireTransportFrontier
    } else {
        & (Join-Path $PSScriptRoot 'verify_campaign_independent_travel_qa.ps1') $RunDirectory
    }
}
foreach ($s in 'A','B') {
    $base=Join-Path $RunDirectory $s
    $log=Get-Content -Raw -LiteralPath (Join-Path $base 'profile\Documents\Battle Brothers\log.html')
    $js=Get-Content -Raw -LiteralPath (Join-Path $base 'mod\ui\screens\menu\modules\main_menu\main_menu_module.js')
    if ([regex]::Matches($js,'createTextButton\("LAN Co-op \(test\)"').Count -ne 1 -or
        [regex]::Matches($log,'COOP_QA_MENU_READY(?=<)').Count -ne 1 -or
        $log -match 'COOP_QA_BOOTSTRAP_FAILED|Script Error') {throw "$s did not render the isolated LAN menu."}
    $press=[regex]::Matches($log,"COOP_QA_MENU_START role=party_$s slot=bbcoop_qa_roundtrip_$s(?=<)")
    $load=[regex]::Matches($log,"COOP_QA_COLD_REQUESTED bbcoop_qa_roundtrip_$s(?=<)")
    if ($m.coopMenuAutoPress) {
        if ($press.Count -ne 1 -or $load.Count -ne 1 -or
            $press[0].Index -le $log.IndexOf('COOP_QA_MENU_READY') -or $load[0].Index -le $press[0].Index) {
            throw "$s did not load exactly its own staged campaign after the menu action."
        }
    } elseif ($press.Count -ne 0 -or $load.Count -ne 0 -or $log -match 'COOP_QA_WORLD_SHOWN') {
        throw "$s launched a game without a menu click."
    }
}
"BB_LAN_MENU=PASS automaticCallback=$($m.coopMenuAutoPress)"
