param([Parameter(Mandatory = $true)][string]$RunDirectory)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'verify_campaign_result_receipt_qa.ps1') $RunDirectory

$m=Get-Content -LiteralPath (Join-Path $RunDirectory 'manifest.json') -Raw | ConvertFrom-Json
$received=(Resolve-Path -LiteralPath $m.receivedHostImage).ProviderPath
$dir=Split-Path -Parent $received
$build='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
if ((Split-Path -Parent $dir) -ne $build -or (Split-Path -Leaf $dir) -notlike 'bootstrap-transfer-*' -or
    (Split-Path -Leaf $received) -ne 'received-host.sav') { throw 'Input is not a two-process QA transfer' }
$hash=(Get-FileHash -LiteralPath $received).Hash
$staged=Join-Path $RunDirectory 'B\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_B.sav'
$senderLog=Get-Content -LiteralPath (Join-Path $dir 'sender.log') -Raw
$guest=Get-Content -LiteralPath (Join-Path $dir 'receiver.log') -Raw
if ($hash -ne $m.receivedHostImageHash -or (Get-FileHash -LiteralPath $staged).Hash -ne $hash -or
    $senderLog -notmatch "BOOTSTRAP_DELIVERED[^\r\n]+SHA256=$hash" -or
    $guest -notmatch "BOOTSTRAP_VERIFIED[^\r\n]+SHA256=$hash") {
    throw 'The guest did not boot the verified network-transferred image'
}
"Campaign wire-import QA passed: verified receiver image, common world, battle, explicit assent, rewards and separate saves"
