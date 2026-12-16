[CmdletBinding()]
param([ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$start=Join-Path $PSScriptRoot 'start_campaign_save_roundtrip_qa.ps1'
$opts=@{}
if($AnchorHwnd){$opts.AnchorHwnd=$AnchorHwnd}
$out=@(& $start @opts)
$found=@($out | Where-Object {$_ -is [string] -and $_.StartsWith('QA_RUN=',[StringComparison]::Ordinal)})
if($found.Count -ne 1){throw 'Initial world preparation did not return one isolated run.'}
$run=$found[0].Substring('QA_RUN='.Length)
if((Split-Path -Parent $run) -cne (Join-Path $b 'qa-runs')){throw 'Wrong preparation folder.'}
$m=Get-Content -Raw -LiteralPath (Join-Path $run 'manifest.json')|ConvertFrom-Json
if($m.run -cne $run -or $m.testExe -cne $exe -or @($m.pids).Count -ne 2){throw 'No verified first-world process manifest.'}
try{
    $deadline=(Get-Date).AddSeconds(120)
    do{
        $loaded=0
        foreach($role in 'A','B'){
            $f=Join-Path $run "$role\profile\Documents\Battle Brothers\log.html"
            if(!(Test-Path -LiteralPath $f)){continue}
            $h=Get-Content -LiteralPath $f -Raw -ErrorAction SilentlyContinue
            if($h -match 'COOP_QA_SAVE_FAILED|Script Error|A critical exception occurr?ed'){throw 'Initial world failed its isolated save check.'}
            if($h -match "COOP_QA_SAVE_RESTORED role=party_$role "){$loaded++}
        }
        if($loaded -eq 2){break}
        Start-Sleep -Seconds 2
    }while((Get-Date) -lt $deadline)
    if($loaded -ne 2){throw 'Timed out preparing the first co-op world.'}
    & (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $run
    "BB_FRESH_SOURCE_RUN=$run"
}finally{
    foreach($role in 'A','B'){
        $id=if($role -eq 'A'){$m.pids[0]}else{$m.pids[1]}
        $q=Get-Process -Id $id -ErrorAction SilentlyContinue
        if(!$q){continue}
        $dll=Join-Path $run "$role\bb-coop-bridge.dll"
        if($q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEq $dll).Count -ne 1){throw 'Not closing another game.'}
        $null=$q.CloseMainWindow()
        if(!$q.WaitForExit(7000)){throw 'Only the verified preparation client was asked to close.'}
    }
}
