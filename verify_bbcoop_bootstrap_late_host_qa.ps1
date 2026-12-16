[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$SourceRun,
    [ValidatePattern('^bb-coop-bootstrap-wire-(?:qa|retry-[a-f0-9]{32})\.exe$')][string]$HelperName='bb-coop-bootstrap-wire-qa.exe'
)
$ErrorActionPreference='Stop'
$run=Get-Item -LiteralPath $SourceRun
$b=$run.Parent.Parent
if(!$run.PSIsContainer -or $run.Name -cnotmatch '^\d{8}-\d{6}-\d{4}$' -or
   $run.Parent.Name -cne 'qa-runs' -or $b.Name -cne 'coop-campaign-1.5.0.15-build' -or
   $b.Parent.Name -cne 'local'){
    throw 'Only an isolated QA fixture can be used.'
}
foreach($item in @($run,$run.Parent,$b,$b.Parent)){
    if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected QA directory link.'}
}
$helper=Join-Path $b.FullName $HelperName
$world=Join-Path $run.FullName 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
if(!(Test-Path -LiteralPath $world -PathType Leaf)){throw 'Missing disposable host world.'}
$stage=Join-Path $b.FullName ('bootstrap-transfer-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $stage
$localGuest='127.0.0.1';$localHost='127.0.0.2'
$reserve=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse($localHost),0))
$port=$reserve.Client.LocalEndPoint.Port
$reserve.Dispose()
$key=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
function Start-LocalHelper([string[]]$Arguments){
    $psi=[Diagnostics.ProcessStartInfo]::new($helper)
    $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true
    $psi.RedirectStandardError=$true
    $psi.Environment['BBCOOP_BOOTSTRAP_KEY']=$key
    foreach($a in $Arguments){$psi.ArgumentList.Add($a)}
    $child=[Diagnostics.Process]::Start($psi)
    [pscustomobject]@{Process=$child;Out=$child.StandardOutput.ReadToEndAsync();Err=$child.StandardError.ReadToEndAsync()}
}
$guest=$null;$hostPeer=$null
try{
    $guest=Start-LocalHelper @('--guest-split-loopback-qa',$localGuest,$localHost,[string]$port,$stage)
    Start-Sleep -Milliseconds 1600
    if($guest.Process.HasExited){throw "Guest stopped before the host bound: $($guest.Err.GetAwaiter().GetResult())"}
    $hostPeer=Start-LocalHelper @('--host-split-loopback-qa',$localHost,$localGuest,$run.FullName,[string]$port)
    if($hostPeer.Process.WaitForExit(3000) -and $hostPeer.Process.ExitCode -ne 0){
        throw "Host did not bind: $($hostPeer.Err.GetAwaiter().GetResult())"
    }
    if(!$guest.Process.WaitForExit(45000) -or !$hostPeer.Process.WaitForExit(45000)){throw 'Transfer timed out.'}
    if($guest.Process.ExitCode -ne 0 -or $hostPeer.Process.ExitCode -ne 0){
        throw ("Transfer failed: "+$guest.Err.GetAwaiter().GetResult()+$hostPeer.Err.GetAwaiter().GetResult())
    }
    $received=Join-Path $stage 'received-host.sav'
    if((Get-FileHash -LiteralPath $received).Hash -cne (Get-FileHash -LiteralPath $world).Hash){throw 'World bytes differ.'}
    'BB_BOOTSTRAP_LATE_HOST=PASS authenticated world SHA-256 verified'
}finally{
    foreach($runProcess in $guest,$hostPeer){
        if($runProcess){
            if(!$runProcess.Process.HasExited){$runProcess.Process.Kill()}
            $runProcess.Process.Dispose()
        }
    }
}