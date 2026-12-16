[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][string]$LocalIPv4,
    [Parameter(Mandatory=$true)][string]$PeerIPv4,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$Port,
    [switch]$ValidateOnly
)

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$helper=Join-Path $b 'bb-coop-peer-probe-qa.exe'
if (!(Test-Path -LiteralPath $helper -PathType Leaf)) {throw 'Build bb-coop-peer-probe-qa first.'}

$addr=[Net.IPAddress]::None
if ($PeerIPv4 -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$' -or
    ![Net.IPAddress]::TryParse($PeerIPv4,[ref]$addr) -or $addr.ToString() -cne $PeerIPv4) {
    throw 'The other role needs one explicit IPv4 address.'
}
$a=$addr.GetAddressBytes()
$private=$a[0] -eq 10 -or ($a[0] -eq 172 -and $a[1] -ge 16 -and $a[1] -le 31) -or
    ($a[0] -eq 192 -and $a[1] -eq 168) -or ($a[0] -eq 100 -and $a[1] -ge 64 -and $a[1] -le 127)
if (!$private -or $a[3] -in @(0,255) -or $LocalIPv4 -ceq $PeerIPv4) {
    throw 'Specify two different, concrete private addresses.'
}
& (Join-Path $PSScriptRoot 'verify_bbcoop_local_private_interface_qa.ps1') -LocalIPv4 $LocalIPv4
if ($ValidateOnly) {
    "BB_PEER_PROBE_PLAN_VALID_NO_NETWORK role=$Role"
    return
}
if ($env:BBCOOP_PEER_PROBE_KEY -cnotmatch '^[0-9A-Fa-f]{64}$') {
    throw 'Set the same temporary peer probe key in both shells before the manual check.'
}
$mode=if($Role -eq 'A'){'host'}else{'guest'}
& $helper $mode private $LocalIPv4 $PeerIPv4 "$Port"
if ($LASTEXITCODE -ne 0) {throw 'The two peers did not finish their authenticated check.'}
