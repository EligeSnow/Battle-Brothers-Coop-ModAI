[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.trackPeerTravel -or !$m.variableRoster) { throw 'Expected a live remote-marker travel run.' }
& (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory

foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $mid=if($role -eq 'A'){'122,-4'}else{'124,-4'}
    $target=if($m.extendedTravel){if($role -eq 'A'){'121,-4'}else{'125,-4'}}else{$mid}
    $first=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_TRACK role=party_$role entity=(\d+) at=123,-4")
    $last=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_TRACK role=party_$role entity=(\d+) at=$target")
    $witness=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_WITNESS role=party_$role remote=$target snapshot=")
    $start=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_MOVE_STARTED role=party_$role target=")
    if ($first.Count -ne 1 -or $last.Count -ne 1 -or $witness.Count -ne 1 -or $start.Count -ne 1 -or
        $first[0].Groups[1].Value -cne $last[0].Groups[1].Value -or
        $first[0].Index -ge $start[0].Index -or $first[0].Index -ge $last[0].Index -or
        $start[0].Index -ge $witness[0].Index -or $last[0].Index -ge $witness[0].Index) {
        throw "$role did not see the same remote marker move to the other company's new tile."
    }
    if ($m.extendedTravel) {
        $middle=[regex]::Matches($text,"COOP_QA_CAMPAIGN_WORLD_TRACK role=party_$role entity=(\d+) at=$mid")
        if ($middle.Count -ne 1 -or $middle[0].Groups[1].Value -cne $first[0].Groups[1].Value -or
            $middle[0].Index -le $first[0].Index -or $middle[0].Index -ge $last[0].Index) {
            throw "$role did not see the same marker on the intermediate tile $mid."
        }
        "$role verified intermediate tile $mid."
    }
    "$role tracked remote marker $($first[0].Groups[1].Value) from 123,-4 to $target."
}
'BB_LIVE_TRAVEL=PASS'
