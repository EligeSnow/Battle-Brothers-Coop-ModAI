[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.protectBattleSettlement) {throw 'Expected a protected settlement test.'}
if (!$m.rejectHostSettlement) {
    & (Join-Path $PSScriptRoot 'verify_campaign_variable_roster_qa.ps1') $RunDirectory
}
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $text=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $pattern="COOP_QA_CAMPAIGN_SETTLEMENT_PREFLIGHT role=party_$role status=READY"
    $pre=[regex]::Matches($text,$pattern)
    $victory=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$role survivors=")
    if ($victory.Count -ne 1 -or $text -match 'Script Error') {throw "$role did not reach actual tactical victory."}
    if ($m.rejectHostSettlement) {
        if ($text -match 'COOP_QA_CAMPAIGN_(TACTICAL_COMMIT_SENT|TACTICAL_COMMIT_RECEIVED|TACTICAL_RESULT_CONFIRMED|RETURN|NATIVE_LOOT_APPLIED|WORLD_OPPONENT_RETIRED|GEAR_APPLIED|HEALTH_APPLIED)' -or
            (Test-Path -LiteralPath (Join-Path $base "savegames\bbcoop_qa_campaign_result_$role.sav"))) {
            throw "$role tried to settle a battle despite the unsuccessful host preflight."
        }
        if ($role -eq 'A') {
            if ($pre.Count -ne 0 -or
                $text -notmatch 'COOP_QA_CAMPAIGN_SETTLEMENT_FIXTURE_UNSAVED_BALANCE role=party_A' -or
                $text -notmatch 'COOP_QA_CAMPAIGN_SETTLEMENT_REJECTED role=party_A reason=private-world-state-changed') {
                throw 'Expected an explicit rejection of changed, unsaved host assets.'
            }
        } elseif ($pre.Count -ne 1 -or $text -notmatch 'COOP_QA_CAMPAIGN_TACTICAL_FAILED campaign-result-agreement-timeout') {
            throw 'The ready guest had not yet waited out the failed settlement.'
        }
    } else {
        $tail=if ($role -eq 'A') {'COOP_QA_CAMPAIGN_TACTICAL_COMMIT_SENT'} else {'COOP_QA_CAMPAIGN_TACTICAL_RECEIPT_SENT'}
        $send=[regex]::Matches($text,$tail)
        if ($pre.Count -ne 1 -or $send.Count -ne 1 -or
            $victory[0].Index -ge $pre[0].Index -or $pre[0].Index -ge $send[0].Index) {
            throw "$role did not pass its local validation before sending settlement consent."
        }
    }
}
if ($m.rejectHostSettlement) {'BB_SETTLEMENT_PREFLIGHT_NEGATIVE=PASS'}else{'BB_SETTLEMENT_PREFLIGHT=PASS'}
