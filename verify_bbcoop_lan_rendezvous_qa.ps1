[CmdletBinding()]
param([switch]$Resume)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build
$dir=Join-Path $root ('lan-handshake-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -Path $dir -ItemType Directory
$exec=(Get-Command pwsh -CommandType Application | Select-Object -First 1).Source
$f=Join-Path $PSScriptRoot 'start_bbcoop_lan_rendezvous_qa.ps1'
function StartProbe([string[]]$argsForProbe) {
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$exec;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    foreach($a in @('-NoLogo','-NoProfile','-NonInteractive','-File',$f)+$argsForProbe){$psi.ArgumentList.Add($a)}
    [Diagnostics.Process]::Start($psi)
}
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
$hostP=$null;$bad=$null;$good=$null;$block=[Net.Sockets.UdpClient]::new()
$serverIp=[Net.IPAddress]::Parse('127.0.0.2')
try{
    # Hold the default gameplay port open if Windows has not already
    # reserved it, so the real offer must use a fallback on every machine.
    $block.Client.ExclusiveAddressUse=$true
    try{$block.Client.Bind([Net.IPEndPoint]::new($serverIp,$script:BBCoopLanGamePort))}
    catch [Net.Sockets.SocketException]{if($_.Exception.NativeErrorCode -notin @(10013,10048)){throw}}
    $hostOptions=@('-Mode','ProbeHost');if($Resume){$hostOptions+='-ProbeResume'}
    $hostP=StartProbe $hostOptions
    $line=$hostP.StandardOutput.ReadLineAsync()
    if(!$line.Wait(18000)){throw 'Loopback host did not report readiness.'}
    if($line.Result -cnotmatch '^BB_LAN_PROBE_HOST port=(\d+) (BBLAN1;.*)$'){throw 'Invalid loopback host listing.'}
    $port=$Matches[1];$beacon=$Matches[2]
    $bad=StartProbe @('-Mode','ProbeJoin','-Peer','127.0.0.2','-Beacon',$beacon,'-ProbePort',$port,'-RejectTestPin')
    $badErr=$bad.StandardError.ReadToEndAsync()
    $badOut=$bad.StandardOutput.ReadToEndAsync()
    if(!$bad.WaitForExit(17000) -or $bad.ExitCode -eq 0 -or $badOut.Result -match 'PROBE_GUEST=PASS'){throw 'A wrong TLS certificate was not refused.'}
    $good=StartProbe @('-Mode','ProbeJoin','-Peer','127.0.0.2','-Beacon',$beacon,'-ProbePort',$port)
    $goodOut=$good.StandardOutput.ReadToEndAsync();$goodErr=$good.StandardError.ReadToEndAsync()
    $hostOut=$hostP.StandardOutput.ReadToEndAsync();$hostErr=$hostP.StandardError.ReadToEndAsync()
    if(!$good.WaitForExit(17000)){throw 'Verified client did not finish.'}
    if($good.ExitCode -ne 0){if(!$hostP.HasExited){$hostP.Kill();$null=$hostP.WaitForExit(5000)};throw "Verified client failed: $($goodErr.Result) $($goodOut.Result) Host: $($hostOut.Result) $($hostErr.Result)"}
    if(!$hostP.WaitForExit(28000)){throw 'Verified server did not finish.'}
    if($good.ExitCode -ne 0 -or $hostP.ExitCode -ne 0){
        throw "Loopback proof failed: $($goodErr.Result) $($hostErr.Result)"
    }
    if($hostOut.Result -notmatch 'BB_LAN_PROBE_PEER_REFUSED' -or
       $hostOut.Result -notmatch 'BB_LAN_PROBE_HOST=PASS' -or
       $goodOut.Result -notmatch 'BB_LAN_PROBE_GUEST=PASS'){
        throw 'Missing successful and refused TLS handoff proofs.'
    }
    $pattern='(?m)^BB_LAN_PROBE_UDP_OFFSET=(100|200|300)\r?$'
    $hostChoice=[regex]::Match($hostOut.Result,$pattern)
    $guestChoice=[regex]::Match($goodOut.Result,$pattern)
    if(!$hostChoice.Success -or !$guestChoice.Success -or $hostChoice.Groups[1].Value -cne $guestChoice.Groups[1].Value){
        throw 'Host and guest did not agree on the same fallback over pinned TLS.'
    }
    $offset=[int]$hostChoice.Groups[1].Value
    foreach($basePort in @($script:BBCoopLanBootstrapPort,$script:BBCoopLanGamePort)){
        if($Resume -and $basePort -ne $script:BBCoopLanGamePort){continue}
        $rx=[Net.Sockets.UdpClient]::new();$tx=[Net.Sockets.UdpClient]::new()
        try {
            $endpoint=[Net.IPEndPoint]::new($serverIp,$basePort+$offset)
            $rx.Client.ExclusiveAddressUse=$true
            $rx.Client.Bind($endpoint);$rx.Client.ReceiveTimeout=3000
            $tx.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0))
            $packet=[byte[]](42,17,99)
            $null=$tx.Send($packet,$packet.Length,$endpoint)
            $from=[Net.IPEndPoint]::new([Net.IPAddress]::Any,0)
            $seen=$rx.Receive([ref]$from)
            if(!$from.Address.Equals([Net.IPAddress]::Loopback) -or [Convert]::ToHexString($seen) -cne '2A1163'){
                throw 'Selected fallback did not deliver the local test packet.'
            }
        }finally{$rx.Dispose();$tx.Dispose()}
    }
    if($Resume){'BB_LAN_RESUME_TLS=PASS matching save and working fallback; split loopback'}else{'BB_LAN_TLS_HANDOFF=PASS working fallback for both ports, wrong pin refused; split loopback'}
}finally{
    $block.Dispose()
    foreach($p in @($bad,$good,$hostP)){
        if ($p){if(!$p.HasExited){$p.Kill();$null=$p.WaitForExit(5000)};$p.Dispose()}
    }
}
