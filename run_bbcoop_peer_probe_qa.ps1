[CmdletBinding()]
param([switch]$RejectWrongKey)

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$exe=Join-Path $b 'bb-coop-peer-probe-qa.exe'
$run=Join-Path $b ('peer-probe-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$previous=$env:BBCOOP_PEER_PROBE_KEY
$env:BBCOOP_PEER_PROBE_KEY=[Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$hostProcess=$null; $guest=$null
try {
    $hostLog=Join-Path $run 'host.log'
    $guestLog=Join-Path $run 'guest.log'
    $hostProcess=Start-Process -FilePath $exe -ArgumentList @('host','loopback','127.0.0.2','127.0.0.1','0') -WindowStyle Hidden -PassThru -RedirectStandardOutput $hostLog -RedirectStandardError (Join-Path $run 'host.err')
    $port=$null
    for($i=0;$i -lt 80;$i++){
        $hostProcess.Refresh()
        if ($hostProcess.HasExited) {throw 'Loopback probe host exited before opening a port.'}
        $line=Get-Content -LiteralPath $hostLog -Raw -ErrorAction SilentlyContinue
        if ($line -match 'BB_PEER_PROBE_READY port=(\d+)') {$port=$Matches[1];break}
        Start-Sleep -Milliseconds 100
    }
    if (!$port) {throw 'The loopback probe host did not report a port.'}
    if ($RejectWrongKey) {
        $env:BBCOOP_PEER_PROBE_KEY=[Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    }
    $guest=Start-Process -FilePath $exe -ArgumentList @('guest','loopback','127.0.0.1','127.0.0.2',$port) -WindowStyle Hidden -PassThru -RedirectStandardOutput $guestLog -RedirectStandardError (Join-Path $run 'guest.err')
    $env:BBCOOP_PEER_PROBE_KEY=$previous
    if (!$guest.WaitForExit(22000) -or !$hostProcess.WaitForExit(22000)) {throw 'The temporary loopback probes did not finish.'}
    if ($RejectWrongKey) {
        $hostFailure=Get-Content -LiteralPath (Join-Path $run 'host.err') -Raw
        $guestFailure=Get-Content -LiteralPath (Join-Path $run 'guest.err') -Raw
        if ($guest.ExitCode -eq 0 -or $hostProcess.ExitCode -eq 0 -or
            $hostFailure -notmatch 'rejected the peer handshake' -or
            $guestFailure -notmatch '(?:waiting for the authenticated host|guest rejected the host handshake)' -or
            (Get-Content -LiteralPath $hostLog,$guestLog -Raw) -match 'BB_PEER_PROBE_(HOST|GUEST)=PASS') {
            throw 'Both participants must refuse the intentionally mismatched keys.'
        }
        'BB_PEER_PROBE_WRONG_KEY=PASS unauthenticated peer refused'
        return
    }
    if ($guest.ExitCode -ne 0 -or $hostProcess.ExitCode -ne 0) {
        Get-Content -LiteralPath (Join-Path $run 'host.err'),(Join-Path $run 'guest.err')
        throw 'The probes did not complete their authenticated round trip.'
    }
    if ((Get-Content -LiteralPath $hostLog -Raw) -notmatch 'BB_PEER_PROBE_HOST=PASS' -or
        (Get-Content -LiteralPath $guestLog -Raw) -notmatch 'BB_PEER_PROBE_GUEST=PASS') {
        throw 'Both participants did not verify the synthetic bidirectional test.'
    }
    $public=@(& $exe guest private '203.0.113.17' '192.168.10.11' 49181 2>&1)
    if ($LASTEXITCODE -eq 0 -or ($public -join ' ') -notmatch 'outside the selected test scope') {
        throw 'The probe would have allowed a non-private interface.'
    }
    'BB_PEER_PROBE_LOOPBACK=PASS both directions; no game or save files'
} finally {
    $env:BBCOOP_PEER_PROBE_KEY=$previous
    foreach($p in @($hostProcess,$guest)) {
        if ($p) {
            $p.Refresh()
            if (!$p.HasExited -and $p.Path -ceq $exe) {Stop-Process -Id $p.Id}
        }
    }
}
