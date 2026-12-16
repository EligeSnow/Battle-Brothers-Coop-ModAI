[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory,[switch]$RequireTransportFrontier)

$ErrorActionPreference='Stop'
$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
if (!$m.agreeJourneyCheckpoint) { throw 'Expected a journey checkpoint agreement run.' }
$reject=[bool]$m.rejectJourneyAgreement
if ($reject) {
    & (Join-Path $PSScriptRoot 'verify_campaign_shared_patrol_qa.ps1') $RunDirectory
} else {
    & (Join-Path $PSScriptRoot 'verify_campaign_post_patrol_travel_qa.ps1') $RunDirectory
}

$sequences=@(); $frontiers=@()
foreach ($role in @('A','B')) {
    $base=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers"
    $log=Get-Content -LiteralPath (Join-Path $base 'log.html') -Raw
    $first=@(Get-ChildItem -LiteralPath $base -Recurse -File -Filter "bbcoop_qa_campaign_result_$role.sav")
    $later=@(Get-ChildItem -LiteralPath $base -Recurse -File -Filter "bbcoop_qa_campaign_journey_$role.sav")
    if ($first.Count -ne 1 -or $first[0].Length -le 0 -or
        $log -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|Script Error') {
        throw "$role has no intact first save or hit a script error."
    }
    if ($role -eq 'B') {
        $matching=(!$reject).ToString().ToLowerInvariant()
        $votes=[regex]::Matches($log,'COOP_QA_CAMPAIGN_JOURNEY_CONSENT_SENT role=party_B matching=(true|false)(?=<)')
        if ($votes.Count -ne 1 -or $votes[0].Groups[1].Value -cne $matching) { throw 'Guest vote differs from scenario.' }
    }
    $accept=[regex]::Matches($log,"COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_PASS role=party_$role seq=(\d+)(?=<)")
    $deny=[regex]::Matches($log,"COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_REJECT role=party_$role seq=(\d+)(?=<)")
    if (($m.journeyAgreementTransportFrontier -or $RequireTransportFrontier) -and !$reject) {
        $prefix=[regex]::Escape("COOP_QA_CAMPAIGN_JOURNEY_FRONTIER role=party_$role F1;seed=$($m.seed);")
        $observed=[regex]::Matches($log, $prefix + '(seq=[1-9]\d*;tick=\d+;roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3})(?=<)')
        if ($observed.Count -ne 1 -or $accept.Count -ne 1 -or $observed[0].Index -ge $accept[0].Index -or
            $observed[0].Groups[1].Value -notlike "seq=$($accept[0].Groups[1].Value);*") {
            throw "$role has no network frontier witness for the agreed world snapshot."
        }
        $frontiers+=$observed[0].Groups[1].Value
    }
    $save=[regex]::Matches($log,"COOP_QA_CAMPAIGN_JOURNEY_SAVED role=party_$role ")
    if ($reject) {
        if ($deny.Count -ne 1 -or $accept.Count -ne 0 -or $save.Count -ne 0 -or $later.Count -ne 0 -or
            $log -match 'COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED') { throw "$role did not stop before committing a mismatched checkpoint." }
        $sequences+=$deny[0].Groups[1].Value
    } else {
        if ($accept.Count -ne 1 -or $deny.Count -ne 0 -or $save.Count -ne 1 -or $later.Count -ne 1 -or
            $later[0].Length -le 0 -or $accept[0].Index -ge $save[0].Index) { throw "$role did not agree before saving." }
        $sequences+=$accept[0].Groups[1].Value
    }
}
if ($sequences[0] -cne $sequences[1] -or $sequences[0] -eq '0') { throw 'Game clients did not witness the same nonzero snapshot sequence.' }
if (($m.journeyAgreementTransportFrontier -or $RequireTransportFrontier) -and !$reject) {
    if ($frontiers.Count -ne 2 -or $frontiers[0] -cne $frontiers[1]) {throw 'The two network frontier witnesses differ.'}
    'BB_JOURNEY_TRANSPORT_FRONTIER=PASS'
}
"BB_JOURNEY_AGREEMENT=PASS rejected=$reject seq=$($sequences[0])"
