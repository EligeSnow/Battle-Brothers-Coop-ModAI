param([Parameter(Mandatory = $true)][string]$RunDirectory, [switch]$ExpectReject)
$ErrorActionPreference = 'Stop'
if ($ExpectReject) { & (Join-Path $PSScriptRoot 'verify_campaign_roster_exchange_qa.ps1') $RunDirectory }
else { & (Join-Path $PSScriptRoot 'verify_campaign_ui_attack_qa.ps1') $RunDirectory }

$logs=@{}
foreach($role in 'A','B') {
    $relative = "$role\profile\Documents\Battle Brothers"
    $logs[$role] = Get-Content -LiteralPath (Join-Path $RunDirectory "$relative\log.html") -Raw
    if ([regex]::Matches($logs[$role],"COOP_QA_CAMPAIGN_TACTICAL_VICTORY role=party_$role survivors=6").Count -ne 1) {
        throw "$role did not see the engine's victory"
    }
    if ($ExpectReject) {
        $save=Join-Path $RunDirectory "$relative\savegames\bbcoop_qa_campaign_result_$role.sav"
        if ($logs[$role] -match 'COOP_QA_CAMPAIGN_RETURN|TACTICAL_COMMIT_RECEIVED|TACTICAL_COMMIT_SENT' -or
            (Test-Path -LiteralPath $save)) {
            throw "$role received or saved an outcome that had not been agreed"
        }
    }
}
if ($ExpectReject) {
    if ([regex]::Matches($logs.B,'COOP_QA_CAMPAIGN_TACTICAL_RECEIPT_SENT').Count -ne 1 -or
        $logs.A -notmatch 'COOP_QA_CAMPAIGN_TACTICAL_FAILED campaign-result-guest-receipt-mismatch' -or
        $logs.B -notmatch 'COOP_QA_CAMPAIGN_TACTICAL_FAILED campaign-result-agreement-timeout') {
        throw 'Mismatching receipt was not visibly rejected and timed out'
    }
    'Campaign result mismatch QA passed: verified victory locally, but no agreed result, rewards or result saves'
} else {
    if ([regex]::Matches($logs.B,'COOP_QA_CAMPAIGN_TACTICAL_RECEIPT_SENT').Count -ne 1 -or
        [regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_TACTICAL_RECEIPT_VERIFIED').Count -ne 1 -or
        [regex]::Matches($logs.A,'COOP_QA_CAMPAIGN_TACTICAL_COMMIT_SENT').Count -ne 1 -or
        [regex]::Matches($logs.B,'COOP_QA_CAMPAIGN_TACTICAL_COMMIT_RECEIVED').Count -ne 1) {
        throw 'Receiver agreement or explicit host commit was not observed exactly once'
    }
    'Campaign result commit QA passed: guest verified the victory, host authorized commit, both saved their own award'
}
