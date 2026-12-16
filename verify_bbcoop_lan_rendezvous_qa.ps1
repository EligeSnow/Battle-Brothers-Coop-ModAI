[CmdletBinding()]
param([switch]$Resume)
$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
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
$hostP=$null;$bad=$null;$good=$null
try{
    $hostOptions=@('-Mode','ProbeHost');if($Resume){$hostOptions+='-ProbeResume'}
    $hostP=StartProbe $hostOptions
    $line=$hostP.StandardOutput.ReadLineAsync()
    if(!$line.Wait(18000)){throw 'Loopback host did not report readiness.'}
    if($line.Result -cnotmatch '^BB_LAN_PROBE_HOST port=(\d+) (BBLAN1;.*)$'){throw 'Invalid loopback host listing.'}
    $port=$Matches[1];$beacon=$Matches[2]
    $bad=StartProbe @('-Mode','ProbeJoin','-Peer','127.0.0.1','-Beacon',$beacon,'-ProbePort',$port,'-RejectTestPin')
    $badErr=$bad.StandardError.ReadToEndAsync()
    $badOut=$bad.StandardOutput.ReadToEndAsync()
    if(!$bad.WaitForExit(17000) -or $bad.ExitCode -eq 0 -or $badOut.Result -match 'PROBE_GUEST=PASS'){throw 'A wrong TLS certificate was not refused.'}
    $good=StartProbe @('-Mode','ProbeJoin','-Peer','127.0.0.1','-Beacon',$beacon,'-ProbePort',$port)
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
    if($Resume){'BB_LAN_RESUME_TLS=PASS saved frontier verified over pinned TLS; loopback only'}else{'BB_LAN_TLS_HANDOFF=PASS verified pin, wrong pin refused, no game or external connection'}
}finally{
    foreach($p in @($bad,$good,$hostP)){
        if ($p){if(!$p.HasExited){$p.Kill();$null=$p.WaitForExit(5000)};$p.Dispose()}
    }
}
