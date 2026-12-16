[CmdletBinding()]
param(
    [string]$SourceRun='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build\qa-runs\20261216-175055-1610',
    [switch]$Auto,
    [switch]$BothMove,
    [switch]$TrackPeerTravel
)

$ErrorActionPreference='Stop'
if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) {
    throw 'Close your running Battle Brothers before the isolated playtest.'
}
$transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $SourceRun -SplitLoopback)
$transfer | Write-Output
$received=@($transfer | Where-Object { $_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal) })
if ($received.Count -ne 1) { throw 'Expected one authenticated bootstrap image.' }
$image=$received[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)
if (!$Auto) {
    Write-Output 'HOST: accept the invitation, move the left-most brother one tile toward center, end turn.'
    Write-Output 'GUEST: accept the invitation; after the enemy, use Thrust with guest brother 1, end turn, then Shoot Bolt with guest brother 3.'
    if ($BothMove -or $TrackPeerTravel) { Write-Output 'Before using Shoot Bolt in the guest window, move guest brother 3 one tile toward the enemy to (12,17).' }
    Write-Output 'Use only these fixture actions. No regular campaign gameplay runs from this command.'
}
& (Join-Path $PSScriptRoot 'start_campaign_wire_import_qa.ps1') -SourceRun $SourceRun -ReceivedHostImage $image -OpponentOffer -BothMove:$BothMove -TrackPeerTravel:$TrackPeerTravel -ManualAttack:(!$Auto) -Visible:(!$Auto)
