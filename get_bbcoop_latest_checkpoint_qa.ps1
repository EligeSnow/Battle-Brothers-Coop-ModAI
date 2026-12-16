[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceRun)

$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$src=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if ((Split-Path -Parent $src) -cne (Join-Path $build 'qa-runs') -or
    (Split-Path -Leaf $src) -cnotmatch '^\d{8}-\d{6}-\d{4}$') {
    throw 'Only an isolated Battle Brothers QA run can be selected.'
}
$manifest=Get-Content -LiteralPath (Join-Path $src 'manifest.json') -Raw | ConvertFrom-Json
if ($manifest.run -cne $src -or $manifest.testExe -cne (Join-Path $root 'win32\BattleBrothers.exe')) {
    throw 'The QA run manifest does not describe this isolated test.'
}
$archive=Join-Path $src 'offline-checkpoint'
if (!(Test-Path -LiteralPath $archive -PathType Container)) {throw 'No published checkpoint is available.'}
if ((Get-Item -LiteralPath $archive -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Redirected checkpoint archive.'}
$dirs=@(Get-ChildItem -LiteralPath $archive -Force -Directory |
    Where-Object Name -match '^checkpoint-[0-9]+$')
if ($dirs.Count -eq 0) {throw 'No published checkpoint is available.'}
foreach ($d in $dirs) {
    if (($d.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        $d.Name -cnotin @('checkpoint-1','checkpoint-2')) {
        throw 'Unexpected checkpoint generation or redirected checkpoint.'
    }
}
$clock=if($manifest.twoBattles){2}elseif($manifest.worldPhase){1}else{0}
$latest=if($dirs.Name -ccontains 'checkpoint-2'){2}else{1}
if ($latest -eq 2 -and (!$manifest.journeyCheckpoint -or $clock -ne 1)) {
    throw 'A newer checkpoint does not match the recorded campaign.'
}
$verifier=Join-Path $build 'bb-coop-pair-archive-qa.exe'
$action=if($latest -eq 2){'verify-journey'}else{'verify'}
$lines=@(& $verifier $action $src "$clock" 2>&1)
if ($LASTEXITCODE -ne 0 -or ($lines -join ' ') -notmatch "BB_QA_OFFLINE_PAIR_VERIFIED[^\r\n]+generation=$latest(?:\s|$)") {
    throw "Checkpoint $latest is incomplete or invalid; no older checkpoint was substituted."
}
[pscustomobject]@{
    generation=$latest
    taskRun=$src
    pair=Join-Path $archive "checkpoint-$latest"
    journeyCheckpoint=($latest -eq 2)
}
