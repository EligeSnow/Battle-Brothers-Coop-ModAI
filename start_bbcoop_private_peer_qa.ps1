[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][string]$LocalIPv4,
    [Parameter(Mandatory=$true)][string]$PeerIPv4,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$BootstrapPort,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$GamePort,
    [string]$SourceRun,
    [ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$WorldSha256,
    [ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$ExpectedBundleFingerprint,
    [switch]$ValidateOnly,
    [switch]$Visible,
    [switch]$ReviewedScenario,
    [switch]$ManualDemo,
    [switch]$SharedPatrolDemo,
    [switch]$JourneyAgreementDemo,
    [switch]$CoopMenuDemo,
    [switch]$CheckLocalInterface,
    [ValidatePattern('^[0-9A-F]{32}$')][string]$SessionTag,
    [ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd
)

$ErrorActionPreference='Stop'
if ($CoopMenuDemo) { $JourneyAgreementDemo=$true }
if ($JourneyAgreementDemo) { $SharedPatrolDemo=$true }
if ($SharedPatrolDemo) { $ReviewedScenario=$true }
if ($CoopMenuDemo -and !$Visible) {throw 'The prepared LAN menu requires a visible window.'}
if ($ManualDemo -and (!$ReviewedScenario -or !$Visible)) {throw 'Manual demo requires the reviewed visible scenario.'}
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$liveMenu=Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker') -PathType Leaf
$helper=Join-Path $b $(if($liveMenu){'bb-coop-campaign-transfer.exe'}else{'bb-coop-bootstrap-wire-qa.exe'})
if($liveMenu -and (!(Test-Path -LiteralPath $helper -PathType Leaf) -or
    ((Get-Item -LiteralPath $helper).Attributes -band [IO.FileAttributes]::ReparsePoint))){
    throw 'The verified campaign transfer tool was not installed.'
}
$roleLauncher=Join-Path $PSScriptRoot 'start_bbcoop_role_qa.ps1'
if ($BootstrapPort -eq $GamePort) { throw 'The bootstrap and game use separate UDP ports.' }
function ConcretePrivate([string]$value) {
    $p=[Net.IPAddress]::None
    if ($value -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$' -or
        ![Net.IPAddress]::TryParse($value,[ref]$p) -or $p.ToString() -cne $value) { return $false }
    $a=$p.GetAddressBytes()
    if ($a[3] -in @(0,255)) { return $false }
    return $a[0] -eq 10 -or
        ($a[0] -eq 172 -and $a[1] -ge 16 -and $a[1] -le 31) -or
        ($a[0] -eq 192 -and $a[1] -eq 168) -or
        ($a[0] -eq 100 -and $a[1] -ge 64 -and $a[1] -le 127)
}
if (!(ConcretePrivate $LocalIPv4) -or !(ConcretePrivate $PeerIPv4) -or $LocalIPv4 -ceq $PeerIPv4) {
    $probe=Join-Path $b $(if($liveMenu){'bb-coop-lan-route.exe'}else{'bb-coop-peer-probe-qa.exe'})
    if ($LocalIPv4 -notmatch '^26\.' -or $PeerIPv4 -notmatch '^26\.' -or
        !(Test-Path -LiteralPath $probe -PathType Leaf)) {
        throw 'Specify two different private LAN or verified Radmin addresses. Public/wildcard binding is not supported.'
    }
    $scope=if($liveMenu){@(& $probe $LocalIPv4 $PeerIPv4 2>&1)}
           else{@(& $probe validate private $LocalIPv4 $PeerIPv4 $GamePort 2>&1)}
    if ($LASTEXITCODE -ne 0 -or ($scope -join ' ') -notmatch $(if($liveMenu){'BB_COOP_LAN_ROUTE=PASS'}else{'BB_PEER_PROBE_SCOPE=PASS'})) {
        throw 'Radmin route not available: verify that both peers are in the same VPN network.'
    }
}
if ($Role -eq 'A') {
    if (!$SourceRun -or $WorldSha256) { throw 'Host must pass SourceRun and cannot override its SHA-256.' }
    $SourceRun=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
    if ((Split-Path -Parent $SourceRun) -cne (Join-Path $b 'qa-runs')) { throw 'Only an isolated source run is allowed.' }
    & (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $SourceRun
    $world=Join-Path $SourceRun 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
    $WorldSha256=(Get-FileHash -LiteralPath $world).Hash
} elseif ($SourceRun -or !$WorldSha256) { throw 'Guest must pass the reviewed host hash, never a SourceRun.' }

$reported=@(& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -ReviewedScenario:$ReviewedScenario -ManualDemo:$ManualDemo -SharedPatrolDemo:$SharedPatrolDemo -JourneyAgreementDemo:$JourneyAgreementDemo -CoopMenuDemo:$CoopMenuDemo)
if ($reported.Count -ne 1 -or $reported[0] -cnotmatch '^BB_COMPAT_FINGERPRINT=[0-9A-F]{64}$') {
    throw 'Could not derive the exact local game-and-mod fingerprint.'
}
$bundle=$reported[0].Substring('BB_COMPAT_FINGERPRINT='.Length)
if ($ExpectedBundleFingerprint -and $bundle -ne $ExpectedBundleFingerprint) {
    throw 'Game or co-op files differ from the fingerprint selected for this session.'
}
# This check is read-only and does not send anything to the other PC.
if ($CheckLocalInterface -or !$ValidateOnly) {
    & (Join-Path $PSScriptRoot 'verify_bbcoop_local_private_interface_qa.ps1') -LocalIPv4 $LocalIPv4
}
# ValidateOnly intentionally avoids inspecting keys, creating dirs, or opening sockets.
if ($ValidateOnly) {
    "BB_PRIVATE_PLAN_VALID_NO_NETWORK role=$Role worldHash=$WorldSha256 bundle=$bundle"
    return
}
if (!$ExpectedBundleFingerprint) { throw 'Both players must agree on the exact build fingerprint before opening a private session.' }
foreach($tool in @($helper,$roleLauncher)){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){throw 'Build the isolated test tools first.'}}
if ($env:BBCOOP_BOOTSTRAP_KEY -cnotmatch '^[0-9A-Fa-f]{64}$' -or
    $env:BBCOOP_SESSION_KEY -cnotmatch '^[0-9A-Fa-f]{64}$' -or
    $env:BBCOOP_BOOTSTRAP_KEY -ieq $env:BBCOOP_SESSION_KEY) {
    throw 'Provide two different, temporary 32-byte keys via the designated environment variables.'
}
if (Get-Process BattleBrothers -ErrorAction SilentlyContinue) { throw 'Close existing Battle Brothers windows before starting a role.' }
$originalBootstrap=$env:BBCOOP_BOOTSTRAP_KEY
$originalSession=$env:BBCOOP_SESSION_KEY
$keys=& (Join-Path $PSScriptRoot 'get_bbcoop_private_session_keys_qa.ps1') -Fingerprint $bundle -BootstrapKey $originalBootstrap -SessionKey $originalSession
try {
    $env:BBCOOP_BOOTSTRAP_KEY=$keys.Bootstrap
    $env:BBCOOP_SESSION_KEY=$keys.Session
    if ($Role -eq 'A') {
        "BB_PRIVATE_HOST_WORLD_SHA256=$WorldSha256"
        $hostReport=Join-Path $b 'bootstrap-host-diagnostic.log'
        Set-Content -LiteralPath $hostReport -Value 'HOST-TRANSFER-START' -Encoding ascii
        $wire=[Diagnostics.ProcessStartInfo]::new($helper)
        $wire.UseShellExecute=$false
        $wire.CreateNoWindow=$true
        $wire.RedirectStandardError=$true
        $wire.RedirectStandardOutput=$true
        foreach($argument in @($(if($liveMenu){'--host'}else{'--host-private-qa'}),$LocalIPv4,$PeerIPv4,[string]$BootstrapPort,$SourceRun)){
            $wire.ArgumentList.Add($argument)
        }
        try{$sender=[Diagnostics.Process]::Start($wire)}
        catch{
            Set-Content -LiteralPath $hostReport -Value 'HOST-TRANSFER-START-FAILED' -Encoding ascii
            throw 'HOST-TRANSFER-START-FAILED'
        }
        try{
            $stdOut=$sender.StandardOutput.ReadToEndAsync()
            $stdErr=$sender.StandardError.ReadToEndAsync()
            $sender.WaitForExit()
            $code=$sender.ExitCode
            $output=$stdOut.GetAwaiter().GetResult()
            $errorText=$stdErr.GetAwaiter().GetResult()
        }finally{$sender.Dispose()}
        $status=if($code -eq 0 -and $output -match '(?m)^BOOTSTRAP_DELIVERED bytes='){
            'HOST-TRANSFER-OK'
        }elseif($errorText -match 'delivery timeout'){
            'HOST-ACK-TIMEOUT'
        }elseif($errorText -match 'WSA ([0-9]{4,6})'){
            'HOST-UDP-'+$Matches[1]
        }else{'HOST-TRANSFER-FAILED'}
        Set-Content -LiteralPath $hostReport -Value "$status;exit=$code" -Encoding ascii
        if($status -cne 'HOST-TRANSFER-OK'){throw $status}
    } else {
        $stage=Join-Path $b ('bootstrap-transfer-'+[guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $stage | Out-Null
        $wire=[Diagnostics.ProcessStartInfo]::new($helper)
        $wire.UseShellExecute=$false
        $wire.CreateNoWindow=$true
        $wire.RedirectStandardError=$true
        $wire.RedirectStandardOutput=$true
        foreach($argument in @($(if($liveMenu){'--join'}else{'--guest-private-qa'}),$LocalIPv4,$PeerIPv4,[string]$BootstrapPort,$stage)){
            $wire.ArgumentList.Add($argument)
        }
        try{$receiver=[Diagnostics.Process]::Start($wire)}
        catch{
            Set-Content -LiteralPath (Join-Path $stage 'receiver.log') -Value 'WORLD-START' -Encoding ascii
            throw 'WORLD-START: world receiver could not be opened.'
        }
        try{
            $stdOut=$receiver.StandardOutput.ReadToEndAsync()
            $stdErr=$receiver.StandardError.ReadToEndAsync()
            $receiver.WaitForExit()
            $code=$receiver.ExitCode
            $output=$stdOut.GetAwaiter().GetResult()
            $errorText=$stdErr.GetAwaiter().GetResult()
        }finally{$receiver.Dispose()}
        $world=Join-Path $stage 'received-host.sav'
        $proof=$null
        if($code -eq 0 -and (Test-Path -LiteralPath $world -PathType Leaf)){
            $length=(Get-Item -LiteralPath $world).Length
            $expectedProof="BOOTSTRAP_VERIFIED cipher=AES-256-GCM bytes=$length SHA256=$WorldSha256"
            if(($output -split '\r?\n') -icontains $expectedProof){
                $proof=$expectedProof
            }
        }
        $result=switch -Regex ($errorText){
            'timed out|timeout'{'WORLD-TIMEOUT';break}
            'route|private join|private IPv4|private local|private VPN|binds are disabled|private bootstrap requires'{'WORLD-ROUTE';break}
            'WSA|socket|bind|sendto|recvfrom|network'{'WORLD-SOCKET';break}
            'ephemeral bootstrap key|secret|authentication|authenticated bootstrap'{'WORLD-AUTH';break}
            'staging|stage file|atomic publication|stage data|outside'{'WORLD-STAGE';break}
            'SHA-256|image'{'WORLD-CHECK';break}
            default{
                if($code -ne 0){'WORLD-NATIVE'}
                elseif(!(Test-Path -LiteralPath $world -PathType Leaf)){'WORLD-MISSING'}
                elseif(!$proof -or (Get-FileHash -LiteralPath $world).Hash -ne $WorldSha256){'WORLD-CHECK'}
                else{'WORLD-VERIFIED'}
            }
        }
        $record=@("$result;exit=$code")
        if($result -ceq 'WORLD-VERIFIED'){$record+=$proof}
        Set-Content -LiteralPath (Join-Path $stage 'receiver.log') -Value $record -Encoding ascii
        if($result -cne 'WORLD-VERIFIED'){throw "${result}: the world was not received; the game was not started."}
    }
    $identityArgs=@{}
    if($SessionTag){$identityArgs=@{SessionTag=$SessionTag;SessionBuild=$bundle}}
    if($AnchorHwnd){$identityArgs.AnchorHwnd=$AnchorHwnd}
    try {
        & $roleLauncher -Role $Role -WorldImage $world -WorldSha256 $WorldSha256 -LocalIPv4 $LocalIPv4 -PeerIPv4 $PeerIPv4 -Port $GamePort -Private -Visible:$Visible -ReviewedScenario:$ReviewedScenario -ManualDemo:$ManualDemo -SharedPatrolDemo:$SharedPatrolDemo -JourneyAgreementDemo:$JourneyAgreementDemo -CoopMenuDemo:$CoopMenuDemo @identityArgs
        if($Role -ceq 'A'){Add-Content -LiteralPath $hostReport -Value 'HOST-ROLE-OK' -Encoding ascii}
    } catch {
        if($Role -ceq 'A'){
            $where=$_.InvocationInfo
            $name=if($where.ScriptName){[IO.Path]::GetFileName($where.ScriptName)}else{'unknown'}
            $type=$_.Exception.GetType().Name
            if($name -cnotmatch '^[A-Za-z0-9_.-]+$'){$name='unknown'}
            if($type -cnotmatch '^[A-Za-z0-9_]+$'){$type='unknown'}
            Add-Content -LiteralPath $hostReport -Value ("HOST-ROLE-FAILED;script={0};line={1};type={2}" -f $name,$where.ScriptLineNumber,$type) -Encoding ascii
        }
        throw
    }
} finally {
    $env:BBCOOP_BOOTSTRAP_KEY=$originalBootstrap
    $env:BBCOOP_SESSION_KEY=$originalSession
}
