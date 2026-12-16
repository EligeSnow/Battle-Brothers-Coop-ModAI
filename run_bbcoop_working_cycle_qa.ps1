[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceRun)
$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
function OnePath([object[]]$rows,[string]$tag,[string]$parent){
    $matches=@($rows | Where-Object {$_ -is [string] -and $_.StartsWith($tag,[StringComparison]::Ordinal)})
    if($matches.Count -ne 1){throw "Missing unique verified $tag path."}
    $r=$matches[0].Substring($tag.Length)
    if((Split-Path -Parent $r) -cne $parent){throw "Path outside isolated $tag runs."}
    $r
}
$out=@(& (Join-Path $PSScriptRoot 'verify_bbcoop_lan_full_cycle_qa.ps1') -SourceRun $SourceRun)
$out | Write-Output
$a=OnePath $out 'BB_SIMPLE_LAN_ROLE_A=' (Join-Path $b 'role-qa')
$g=OnePath $out 'BB_SIMPLE_LAN_ROLE_B=' (Join-Path $b 'role-qa')
$stage=@(& (Join-Path $PSScriptRoot 'stage_bbcoop_standalone_pair_qa.ps1') -HostRun $a -GuestRun $g)
$stage | Write-Output
$ready=OnePath $stage 'BB_STANDALONE_PAIR_STAGED=' (Join-Path $b 'qa-runs')
$cold=@(& (Join-Path $PSScriptRoot 'start_campaign_result_rejoin_qa.ps1') -SourceRun $ready -UseJourneyCheckpoint -TransferGuestSave -ProveDamagedGuestIsRejected)
$cold | Write-Output
$run=OnePath $cold 'QA_RUN=' (Join-Path $b 'qa-runs')
$m=Get-Content -Raw -LiteralPath (Join-Path $run 'manifest.json')|ConvertFrom-Json
if($m.run -cne $run -or $m.testExe -cne $exe -or $m.sourceRun -cne $ready -or !$m.journeyCheckpoint -or
   @($m.pids).Count -ne 2){throw 'Cold test manifest does not describe the verified pair.'}
try{
    $until=(Get-Date).AddSeconds(100)
    do{
        $witness=0
        foreach($s in 'A','B'){
            $f=Join-Path $run "$s\profile\Documents\Battle Brothers\log.html"
            if(!(Test-Path -LiteralPath $f)){continue}
            $h=Get-Content -Raw -LiteralPath $f -ErrorAction SilentlyContinue
            if($h -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED[^<]*|Script Error'){throw $Matches[0]}
            if($h -match "COOP_QA_CAMPAIGN_REJOIN role=party_$s "){$witness++}
        }
        if($witness -eq 2){break}
        Start-Sleep -Seconds 2
    }while((Get-Date) -lt $until)
    if($witness -ne 2){throw 'Each fresh process must restore its own archived save.'}
    & (Join-Path $PSScriptRoot 'verify_campaign_result_rejoin_qa.ps1') $run
    'BB_WORKING_LAN_CYCLE=PASS handoff, common battle, different saves, damaged file refused, cold resume'
}finally{
    foreach($s in 'A','B'){
        $id=if($s -eq 'A'){$m.pids[0]}else{$m.pids[1]}
        $q=Get-Process -Id $id -ErrorAction SilentlyContinue
        if(!$q){continue}
        $dll=Join-Path $run "$s\bb-coop-bridge.dll"
        if($q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEq $dll).Count -ne 1){
            throw 'Cold process identity does not match; not closing any other game.'
        }
        $null=$q.CloseMainWindow()
        if(!$q.WaitForExit(7000)){throw 'Only the verified cold client was asked to close.'}
    }
}
