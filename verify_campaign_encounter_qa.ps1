param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_roster_exchange_qa.ps1') $RunDirectory

$witness=@{}
foreach ($role in 'A','B') {
    $file=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html"
    $text=Get-Content -LiteralPath $file -Raw
    $proofEvent=if($role -eq 'A'){'COOP_QA_CAMPAIGN_TACTICAL_ACK'}else{'COOP_QA_CAMPAIGN_TACTICAL_MATCHED'}
    $exact=[regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_LOCAL role=party_$role fighters=6 active=(party_[AB]:[1-3]) witness=([^<]+)")
    if ($text -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|COOP_QA_BOOTSTRAP_FAILED|Script Error' -or
        [regex]::Matches($text,"COOP_QA_CAMPAIGN_TACTICAL_ENTER role=party_$role").Count -ne 1 -or
        [regex]::Matches($text,'COOP_QA_CAMPAIGN_TACTICAL_SPAWNED fighters=6').Count -ne 1 -or
        $exact.Count -ne 1 -or [regex]::Matches($text,$proofEvent).Count -ne 1) {
        throw "$role did not transition and prove the same campaign-derived roster"
    }
    $w=$exact[0].Groups[2].Value
    foreach($side in 'A','B') {
        if ([regex]::Matches($w,";party_${side}:[1-3],[A-F0-9]+,-?\d+,-?\d+,\d+,\d+").Count -ne 3) {
            throw "$role does not have three initialized test fighters from $side"
        }
    }
    $witness[$role]=$w
}
if ($witness.A -cne $witness.B) { throw 'Campaign clients differ about six fighters or the first active actor' }
'Campaign encounter QA passed: both entered from the shared image, six roster-identified test fighters and one matching first turn'
