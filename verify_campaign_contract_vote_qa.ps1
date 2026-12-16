[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RunDirectory)

$ErrorActionPreference='Stop'
$m=Get-Content -Raw -LiteralPath (Join-Path $RunDirectory 'manifest.json') | ConvertFrom-Json
if (!$m.contractVote -or !$m.contractPreviewDetails) {throw 'Expected a reviewed contract vote scenario.'}
& (Join-Path $PSScriptRoot 'verify_campaign_contract_catalog_qa.ps1') $RunDirectory
$guestVote=if($m.guestDeclinesContractVote){'0'}else{'1'}
$hostVote=if($m.declineContractVote){'0'}else{'1'}
$expected=if($m.declineContractVote -or $m.guestDeclinesContractVote){'DECLINED'}else{'AGREED'}
$ids=@();$gates=@()
foreach ($role in 'A','B') {
    $log=Join-Path $RunDirectory "$role\profile\Documents\Battle Brothers\log.html"
    $s=Get-Content -LiteralPath $log -Raw
    $cast=[regex]::Matches($s,"COOP_QA_CAMPAIGN_CONTRACT_VOTE_CAST role=party_$role offer=(\d+) vote=(0|1)(?=<)")
    $preview=[regex]::Matches($s,"COOP_QA_CAMPAIGN_CONTRACT_PREVIEW role=party_$role nonce=42 offer=(\d+) status=OK(?=<)")
    $verdict=[regex]::Matches($s,"COOP_QA_CAMPAIGN_CONTRACT_VOTE_RESULT role=party_$role offer=(\d+) result=(AGREED|DECLINED) active=0(?=<)")
    if ($preview.Count -ne 1 -or $verdict.Count -ne 1 -or
        $verdict[0].Index -le $preview[0].Index -or
        $verdict[0].Groups[1].Value -cne $preview[0].Groups[1].Value -or
        $verdict[0].Groups[2].Value -cne $expected -or
        $s -match '(?i)contract activated:|COOP_QA_BOOTSTRAP_FAILED|Script Error') {
        throw "$role has no verified choice without an active contract."
    }
    if ($m.contractNegotiationPrereq) {
        $gate=[regex]::Matches($s,"COOP_QA_CAMPAIGN_CONTRACT_NEGOTIATION_GATE role=party_$role offer=(\d+) gate=([A-Z_]+) town=(\d+) active=0(?=<)")
        $want=if($expected -eq 'AGREED'){@('VISIT_EMPLOYER','EMPLOYER_UNCLEAR')}else{@('DECLINED')}
        if ($gate.Count -ne 1 -or $gate[0].Index -ge $verdict[0].Index -or
            $gate[0].Groups[1].Value -cne $verdict[0].Groups[1].Value -or
            $gate[0].Groups[2].Value -cnotin $want -or
            ($gate[0].Groups[2].Value -ceq 'VISIT_EMPLOYER' -and [int]$gate[0].Groups[3].Value -le 0) -or
            ($gate[0].Groups[2].Value -ceq 'EMPLOYER_UNCLEAR' -and [int]$gate[0].Groups[3].Value -ne 0) -or
            $s -match '(?i)showing contract:') {
            throw "$role did not enforce the employer visit before negotiation."
        }
        $gates+=$gate[0].Groups[2].Value+':'+$gate[0].Groups[3].Value
    }
    $ids+=$verdict[0].Groups[1].Value
    if ($role -eq 'A') {
        $raw=[regex]::Matches($s,"COOP_QA_CAMPAIGN_CONTRACT_VOTE_RECEIVED role=party_A offer=(\d+) vote=$guestVote(?=<)")
        if ($raw.Count -ne 1 -or $raw[0].Groups[1].Value -cne $ids[0] -or $raw[0].Index -ge $verdict[0].Index) {
            throw 'Host did not receive the guest choice before announcing a result.'
        }
    }
    if ($role -eq 'A' -and $guestVote -eq '0') {
        if ($cast.Count -ne 0) {throw 'Guest declined; host should not open a review dialog.'}
        continue
    }
    $minIndex=if($role -eq 'A'){$raw[0].Index}else{$preview[0].Index}
    $vote=if($role -eq 'A'){$hostVote}else{$guestVote}
    if ($cast.Count -ne 1 -or $cast[0].Index -le $minIndex -or $verdict[0].Index -le $cast[0].Index -or
        $cast[0].Groups[1].Value -cne $verdict[0].Groups[1].Value -or $cast[0].Groups[2].Value -cne $vote) {
        throw "$role did not explicitly choose the verified vote."
    }
}
if ($ids[0] -cne $ids[1]) {throw 'The two votes did not concern the same offer.'}
if ($m.contractNegotiationPrereq) {
    if ($gates.Count -ne 2 -or $gates[0] -cne $gates[1]) {throw 'The clients disagreed about the employer location.'}
    'BB_CONTRACT_NEGOTIATION_PREREQ=PASS'
}
"BB_CONTRACT_VOTE=PASS offer=$($ids[0]) result=$expected active=0"
