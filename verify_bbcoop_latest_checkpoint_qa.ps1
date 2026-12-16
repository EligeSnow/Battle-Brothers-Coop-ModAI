[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$OneCheckpointRun,
    [Parameter(Mandatory=$true)][string]$TwoCheckpointsRun
)
$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$docs=Join-Path $build 'qa-runs'
$selector=Join-Path $PSScriptRoot 'get_bbcoop_latest_checkpoint_qa.ps1'
$first=& $selector -SourceRun $OneCheckpointRun
$second=& $selector -SourceRun $TwoCheckpointsRun
if ($first.generation -ne 1 -or $second.generation -ne 2) {throw 'Expected one known single and one known double checkpoint.'}
if ((Split-Path -Parent $second.taskRun) -cne $docs) {throw 'Unexpected outside QA source.'}
$name='{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'),(Get-Random -Minimum 1000 -Maximum 9999)
$negative=Join-Path $docs $name
New-Item -ItemType Directory -Path $negative | Out-Null
if ((Resolve-Path -LiteralPath $negative).ProviderPath -cne $negative) {throw 'Unexpected negative fixture path.'}
Copy-Item -LiteralPath (Join-Path $second.taskRun 'offline-checkpoint') -Destination (Join-Path $negative 'offline-checkpoint') -Recurse
@{
    run=$negative
    testExe=Join-Path $root 'win32\BattleBrothers.exe'
    worldPhase=$true
    journeyCheckpoint=$true
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $negative 'manifest.json') -Encoding utf8
$bad=Join-Path $negative 'offline-checkpoint\checkpoint-2\guest.sav'
$bytes=[IO.File]::ReadAllBytes($bad)
if ($bytes.Length -lt 4096) {throw 'Expected a real guest save in the copied negative fixture.'}
$bytes[4095]=$bytes[4095] -bxor 1
[IO.File]::WriteAllBytes($bad,$bytes)
$archiver=Join-Path $build 'bb-coop-pair-archive-qa.exe'
& $archiver verify $negative 1
if ($LASTEXITCODE -ne 0) {throw 'The deliberately corrupted second copy changed the first checkpoint.'}
$rejected=$false
try {
    $out=& $selector -SourceRun $negative
} catch {
    if ($_.Exception.Message -notmatch 'Checkpoint 2 is incomplete or invalid; no older checkpoint was substituted.') {throw}
    $rejected=$true
}
if (!$rejected) {throw 'Corrupt newest checkpoint did not fail closed.'}
"BB_LATEST_CHECKPOINT=PASS one=1 two=2 corruptLatest=REJECTED fixture=$negative"
