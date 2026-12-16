[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceRun)

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$docs=Join-Path $build 'qa-runs'
$testExe=Join-Path $root 'win32\BattleBrothers.exe'

function Read-QARunPath($output) {
    $paths=@($output | Where-Object { $_ -is [string] -and $_.StartsWith('QA_RUN=',[StringComparison]::Ordinal) })
    if ($paths.Count -ne 1) {throw 'Expected one pinned QA run.'}
    $run=(Resolve-Path -LiteralPath $paths[0].Substring(7)).ProviderPath
    if ((Split-Path -Parent $run) -cne $docs -or (Split-Path -Leaf $run) -cnotmatch '^\d{8}-\d{6}-\d{4}$') {
        throw 'Unexpected QA run path.'
    }
    return $run
}
function Close-QARole([string]$run,[ValidateSet('A','B')][string]$role) {
    if (!$run) {return}
    $path=Join-Path $run 'manifest.json'
    $file=Get-Item -LiteralPath $path
    $m=Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    if ($m.run -cne $run -or $m.testExe -cne $testExe -or @($m.pids).Count -ne 2) {
        throw 'QA run manifest did not match the two isolated games.'
    }
    $id=if($role -eq 'A'){$m.pids[0]}else{$m.pids[1]}
    $process=Get-Process -Id $id -ErrorAction SilentlyContinue
    if (!$process) {return}
    if ($process.Path -cne $testExe -or [Math]::Abs(($file.CreationTime - $process.StartTime).TotalSeconds) -gt 15) {
        throw "Refusing to close a process that does not match test role $role."
    }
    $null=$process.CloseMainWindow()
    if (!$process.WaitForExit(6000)) {throw "The isolated role $role did not close normally."}
}
function Wait-QAProof([string]$run,[string[]]$roles,[string]$pattern,[int]$seconds) {
    $deadline=(Get-Date).AddSeconds($seconds)
    do {
        $done=0
        foreach ($role in $roles) {
            $logPath=Join-Path $run "$role\profile\Documents\Battle Brothers\log.html"
            if (!(Test-Path -LiteralPath $logPath)) {continue}
            $text=Get-Content -LiteralPath $logPath -Raw -ErrorAction SilentlyContinue
            if ($text -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED|COOP_QA_BOOTSTRAP_FAILED|Script Error|Unknown exception') {
                $summary=[regex]::Matches($text,'COOP_QA_(?:CAMPAIGN_TACTICAL_FAILED|BOOTSTRAP_FAILED)[^<]+|Script Error|Unknown exception') |
                    Select-Object -Last 3 -ExpandProperty Value
                throw "Role ${role}: $($summary -join '; ')"
            }
            if ($text -match ($pattern.Replace('ROLE',$role))) {$done++}
        }
        if ($done -eq $roles.Count) {return}
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)
    throw 'Timed out waiting for the approved game-state proof.'
}
function PairHashes([string]$run) {
    foreach ($generation in @(1,2)) {
        foreach ($role in @('host','guest')) {
            (Get-FileHash -LiteralPath (Join-Path $run "offline-checkpoint\checkpoint-$generation\$role.sav")).Hash
        }
    }
}

$source=$null; $rejoin=$null
try {
    if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) {throw 'Close existing Battle Brothers windows before the isolated recovery test.'}
    $transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $SourceRun)
    $transfer | Write-Output
    $paths=@($transfer | Where-Object {$_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal)})
    if ($paths.Count -ne 1) {throw 'Expected one authenticated bootstrap image.'}
    $image=$paths[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)
    $out=@(& (Join-Path $PSScriptRoot 'start_campaign_wire_import_qa.ps1') -SourceRun $SourceRun -ReceivedHostImage $image -JourneyCheckpoint)
    $out | Write-Output
    $source=Read-QARunPath $out
    Wait-QAProof $source @('A','B') 'COOP_QA_CAMPAIGN_POST_PATROL_ARRIVED role=party_ROLE' 125
    & (Join-Path $PSScriptRoot 'verify_campaign_post_patrol_travel_qa.ps1') $source
    $tool=Join-Path $build 'bb-coop-pair-archive-qa.exe'
    & $tool commit $source 1
    if($LASTEXITCODE -ne 0){throw 'Could not commit battle pair.'}
    & $tool commit-journey $source 1
    if($LASTEXITCODE -ne 0){throw 'Could not commit journey pair.'}
    $hashes=(PairHashes $source) -join ','
    Close-QARole $source B
    Wait-QAProof $source @('A') 'COOP_QA_CAMPAIGN_PEER_LOST role=party_ROLE phase=WORLD' 25
    if (((PairHashes $source) -join ',') -cne $hashes) {throw 'The disconnect changed a committed save.'}
    'BB_WORLD_PEER_LOST_CHECKPOINTS_UNCHANGED'
    Close-QARole $source A
    $finished=$source
    $source=$null

    $out=@(& (Join-Path $PSScriptRoot 'start_campaign_result_rejoin_qa.ps1') -SourceRun $finished -SelectLatestCheckpoint)
    $out | Write-Output
    $rejoin=Read-QARunPath $out
    Wait-QAProof $rejoin @('A','B') 'COOP_QA_CAMPAIGN_REJOIN role=party_ROLE' 100
    & (Join-Path $PSScriptRoot 'verify_campaign_result_rejoin_qa.ps1') $rejoin
    'BB_JOURNEY_DISCONNECT_RECOVERY=PASS'
} finally {
    if ($source) { Close-QARole $source B; Close-QARole $source A }
    if ($rejoin) { Close-QARole $rejoin B; Close-QARole $rejoin A }
}
