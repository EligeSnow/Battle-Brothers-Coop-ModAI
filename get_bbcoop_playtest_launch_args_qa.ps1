[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][string]$LocalIPv4,
    [Parameter(Mandatory=$true)][string]$PeerIPv4,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$BootstrapPort,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$GamePort,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$Fingerprint,
    [string]$WorldSource,
    [switch]$ManualDemo,
    [switch]$ValidateOnly
)

# Get structured arguments only. The existing private launcher remains the
# authority for exact install, isolated saves, private peers and key checks.
$ErrorActionPreference='Stop'
if ($BootstrapPort -eq $GamePort) {throw 'Use different ports for bootstrap and game.'}
foreach ($ip in @($LocalIPv4,$PeerIPv4)) {
    $parsed=[Net.IPAddress]::None
    if ($ip -cnotmatch '^\d{1,3}(?:\.\d{1,3}){3}$' -or
        ![Net.IPAddress]::TryParse($ip,[ref]$parsed) -or $parsed.ToString() -cne $ip) {
        throw 'Give both peers a concrete IPv4 address.'
    }
}
if ($LocalIPv4 -ceq $PeerIPv4) {throw 'Use a separate address for each peer.'}
if ([string]::IsNullOrWhiteSpace($WorldSource)) {throw 'Host needs a QA run folder; guest needs the host save SHA-256.'}
$script=Join-Path $PSScriptRoot 'start_bbcoop_private_peer_qa.ps1'
$argsForChild=[Collections.Generic.List[string]]::new()
foreach ($item in @('-NoLogo','-NoProfile','-NonInteractive','-File',$script,
    '-Role',$Role,'-LocalIPv4',$LocalIPv4,'-PeerIPv4',$PeerIPv4,
    '-BootstrapPort',"$BootstrapPort",'-GamePort',"$GamePort",
    '-ExpectedBundleFingerprint',$Fingerprint.ToUpperInvariant(),'-JourneyAgreementDemo','-CoopMenuDemo','-Visible')) {
    $argsForChild.Add($item)
}
if ($Role -eq 'A') {
    if ($WorldSource.StartsWith('-',[StringComparison]::Ordinal)) {throw 'Use a full QA run folder path.'}
    $argsForChild.Add('-SourceRun')
    $argsForChild.Add($WorldSource)
} else {
    if ($WorldSource -cnotmatch '^[0-9A-Fa-f]{64}$') {throw 'Guest needs the host save SHA-256.'}
    $argsForChild.Add('-WorldSha256')
    $argsForChild.Add($WorldSource.ToUpperInvariant())
}
if ($ManualDemo) {$argsForChild.Add('-ManualDemo')}
if ($ValidateOnly) {$argsForChild.Add('-ValidateOnly');$argsForChild.Add('-CheckLocalInterface')}
$argsForChild.ToArray()
