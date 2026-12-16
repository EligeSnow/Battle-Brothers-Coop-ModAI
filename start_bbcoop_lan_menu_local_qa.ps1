[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$SourceRun,
    [switch]$ValidateOnly,
    [switch]$Automated
)
$ErrorActionPreference='Stop'
if ($ValidateOnly -and $Automated) {throw 'Choose validation or automatic regression, not both.'}
$root='C:\Games\Battle Brothers - COOP TEST'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$runRoot=Join-Path $build 'qa-runs'
$src=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if ((Split-Path -Parent $src) -cne $runRoot -or
    (Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Only an isolated source QA run is accepted.'
}
& (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $src
& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -CoopMenuDemo
if ($ValidateOnly) {
    'BB_LAN_LOCAL_PLAN=PASS no game, network or keys needed'
    return
}
if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) {
    throw 'Close your running Battle Brothers before the isolated local test.'
}
$transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $src)
$images=@($transfer | Where-Object {$_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal)})
if ($images.Count -ne 1) {throw 'No single verified loopback bootstrap image.'}
$image=$images[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)
$launcher=Join-Path $PSScriptRoot 'start_campaign_wire_import_qa.ps1'
$out=@(& $launcher -SourceRun $src -ReceivedHostImage $image -AgreeJourneyCheckpoint -CoopMenuDemo -Visible:(!$Automated) -CoopMenuAutoPress:$Automated)
$out | Write-Output
if (!$Automated) {
    '������� LAN Co-op (test) � ����� �����. ����� ������� ��⮬���᪨� �業�਩ ������.'
    return
}
$runs=@($out | Where-Object {$_ -is [string] -and $_.StartsWith('QA_RUN=',[StringComparison]::Ordinal)})
if($runs.Count -ne 1) {throw 'No unique generated local run.'}
$run=$runs[0].Substring('QA_RUN='.Length)
if ((Split-Path -Parent $run) -cne $runRoot) {throw 'Unexpected generated local run path.'}
$mf=Get-Item -LiteralPath (Join-Path $run 'manifest.json')
$m=Get-Content -Raw -LiteralPath $mf.FullName | ConvertFrom-Json
$exe=Join-Path $root 'win32\BattleBrothers.exe'
if ($m.run -cne $run -or $m.testExe -cne $exe -or @($m.pids).Count -ne 2 -or
    !$m.coopMenuDemo -or !$m.coopMenuAutoPress) {throw 'Refusing to manage processes outside the loopback menu test.'}
try {
    $deadline=(Get-Date).AddSeconds(125)
    do {
        $ready=0
        foreach($role in 'A','B') {
            $logPath=Join-Path $run "$role\profile\Documents\Battle Brothers\log.html"
            if (!(Test-Path -LiteralPath $logPath)) {continue}
            $h=Get-Content -Raw -LiteralPath $logPath -ErrorAction SilentlyContinue
            if ($h -match 'COOP_QA_BOOTSTRAP_FAILED[^<]*|COOP_QA_CAMPAIGN_TACTICAL_FAILED[^<]*|Script Error'){throw $Matches[0]}
            if ($h -match "COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=party_$role "){$ready++}
        }
        if ($ready -eq 2) {break}
        Start-Sleep -Seconds 2
    } while((Get-Date) -lt $deadline)
    if ($ready -ne 2) {throw 'Both local roles did not reach the checkpoint in time.'}
    & (Join-Path $PSScriptRoot 'verify_bbcoop_lan_menu_qa.ps1') $run
    'BB_LAN_LOCAL_REGRESSION=PASS'
} finally {
    foreach ($role in 'A','B') {
        $id=if($role -eq 'A'){$m.pids[0]}else{$m.pids[1]}
        $q=Get-Process -Id $id -ErrorAction SilentlyContinue
        if (!$q) {continue}
        $dll=Join-Path $run "$role\bb-coop-bridge.dll"
        if ($q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEq $dll).Count -ne 1) {
            throw 'Test process identity changed; no close attempted.'
        }
        $null=$q.CloseMainWindow()
        if (!$q.WaitForExit(7000)) {throw 'Isolated test client did not close normally.'}
    }
}
