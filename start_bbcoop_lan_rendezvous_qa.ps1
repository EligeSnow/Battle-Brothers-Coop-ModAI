[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Host','ResumeHost','Join','ProbeHost','ProbeJoin','Validate')][string]$Mode,
    [string]$Peer,
    [string]$Beacon,
    [ValidateRange(0,65535)][int]$ProbePort=0,
    [switch]$RejectTestPin,[switch]$ProbeResume,
    [ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
$probe=$Mode -like 'Probe*'
if (($ProbePort -or $RejectTestPin -or $ProbeResume) -and !$probe){throw 'Loopback test options are only available in probe mode.'}
$buildRoot='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
$manual=!$probe
$resumeMode=$Mode -ceq 'ResumeHost' -or $ProbeResume
function Get-CoopBuildIdentity {
    $value=& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -JourneyAgreementDemo -ManualDemo:$manual
    if ($value -cnotmatch '^BB_COMPAT_FINGERPRINT=[A-F0-9]{64}$') {throw 'Cannot determine this co-op build.'}
    $value.Substring('BB_COMPAT_FINGERPRINT='.Length)
}
function Find-CoopSourceRun {
    foreach($d in (Get-ChildItem -LiteralPath (Join-Path $buildRoot 'qa-runs') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)){
        if($d.Name -cnotmatch '^\d{8}-\d{6}-\d{4}$' -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
        $a=Join-Path $d.FullName 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
        $b=Join-Path $d.FullName 'B\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_B.sav'
        if (!(Test-Path -LiteralPath $a -PathType Leaf) -or !(Test-Path -LiteralPath $b -PathType Leaf)){continue}
        try{
            $null=& (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $d.FullName
            return $d.FullName
        } catch {continue}
    }
    return $null
}
$build=if($probe){'1'*64}else{Get-CoopBuildIdentity}
if($Mode -eq 'Validate'){
    $prebuilt=Find-CoopSourceRun
    if(!@(Get-CoopLanBinding).Count){throw '��� ��⮢��� �����쭮�� IPv4 ��� ���᪠ ���.'}
    if($prebuilt){'BB_LAN_SIMPLE_READY=PASS prepared source and network adapter; no connection'}
    else{'BB_LAN_SIMPLE_READY=PASS initial QA world is generated on first Host; no connection'}
    return
}
Add-Type -Path (Join-Path $PSScriptRoot 'src\session\lan_rendezvous_qa.cs')
$launcher=Join-Path $PSScriptRoot 'start_bbcoop_private_peer_qa.ps1'
$anchorArg=@{}
if($AnchorHwnd -and !$probe){$anchorArg.AnchorHwnd=$AnchorHwnd}
if (!$probe -and (Get-Process BattleBrothers -ErrorAction SilentlyContinue)){
    throw '���砫� ���ன� ���筮� ���� Battle Brothers, �⮡� �� ᬥ��� ��䨫�.'
}
if ($Mode -eq 'Host' -or $Mode -eq 'ResumeHost' -or $Mode -eq 'ProbeHost'){
    $checkpoint=$null
    if($resumeMode){
        if($probe){
            $checkpoint=[pscustomobject]@{Role='A';SessionTag=('4'*32);SessionBuild=$build;WorldHash=('2'*64);
                Snapshot='F1;seed=20261206;seq=9;tick=1;roster=1;command=10;host=0,0,1,0'}
        }else{$checkpoint=& (Join-Path $PSScriptRoot 'find_bbcoop_host_checkpoint_qa.ps1') -Build $build}
    }
    $src=if($probe -or $resumeMode){$null}else{Find-CoopSourceRun}
    if(!$src -and !$probe -and !$resumeMode){
        Write-Host 'BB_LAN_PREPARING_WORLD'
        $out=@(& (Join-Path $PSScriptRoot 'prepare_bbcoop_fresh_world_qa.ps1') @anchorArg)
        $rows=@($out|Where-Object {$_ -is [string] -and $_.StartsWith('BB_FRESH_SOURCE_RUN=',[StringComparison]::Ordinal)})
        if($rows.Count -ne 1){throw '�� 㤠���� �����⮢��� ���� ��⮢� ���.'}
        $src=$rows[0].Substring('BB_FRESH_SOURCE_RUN='.Length)
    }
    $world=if($resumeMode){$checkpoint.WorldHash}elseif($probe){'2'*64}else{
        (Get-FileHash -LiteralPath (Join-Path $src 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav')).Hash
    }
    $room=[guid]::NewGuid().ToString('N').ToUpperInvariant()
    $certificate=[BBCoopLanQA.Rendezvous]::CreateCertificate()
    $pin=[BBCoopLanQA.Rendezvous]::Pin($certificate)
    $announce=New-CoopLanBeacon $room $build $pin -Resume:$resumeMode
    $boot=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    do { $session=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)) } while ($session -ceq $boot)
    $ready=@()
    $chosen=$null
    try {
        $bindings=if($probe){
            @([pscustomobject]@{Local=[Net.IPAddress]::Loopback; Broadcast=$null; Mask=$null})
        }else{@(Get-CoopLanBinding)}
        foreach($bind in $bindings){
            $server=$null;$broadcaster=$null
            try {
                $port=if($probe){$ProbePort}else{$script:BBCoopLanControlPort}
                $server=[Net.Sockets.TcpListener]::new($bind.Local,$port)
                $server.ExclusiveAddressUse=$true
                $server.Start(2)
                if(!$probe){
                    $broadcaster=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new($bind.Local,0))
                    $broadcaster.EnableBroadcast=$true
                    $broadcaster.Ttl=1
                }
                $ready+= [pscustomobject]@{ Binding=$bind; Server=$server; Broadcaster=$broadcaster }
            }
            catch {
                if($server){$server.Stop()}
                if($broadcaster){$broadcaster.Dispose()}
            }
        }
        if(!$ready.Count){throw '�� 㤠���� ������ ���⥫� �� ��⭮� ����䥩�.'}
        $beaconText=[Text.Encoding]::ASCII.GetString($announce)
        if($probe){"BB_LAN_PROBE_HOST port=$($ready[0].Server.LocalEndpoint.Port) $beaconText"}
        else{'BB_LAN_HOST_READY'}
        $deadline=(Get-Date).AddSeconds($(if($probe){35}else{150}))
        $nextBeacons=[datetime]::MinValue
        while((Get-Date) -lt $deadline -and !$chosen){
            $now=Get-Date
            if(!$probe -and $now -ge $nextBeacons){
                foreach($item in $ready){
                    try{
                        $dest=[Net.IPEndPoint]::new($item.Binding.Broadcast,$script:BBCoopLanDiscoveryPort)
                        $null=$item.Broadcaster.Send($announce,$announce.Length,$dest)
                    }catch [Net.Sockets.SocketException] {}
                }
                $nextBeacons=$now.AddMilliseconds(800)
            }
            foreach($item in $ready){
                if(!$item.Server.Pending()){continue}
                $peerSocket=$item.Server.AcceptTcpClient()
                $tls=$null
                try {
                    $peerAddress=([Net.IPEndPoint]$peerSocket.Client.RemoteEndPoint).Address
                    if($probe){
                        if(![Net.IPAddress]::IsLoopback($peerAddress)){continue}
                    }elseif(!(Test-CoopSameLan $item.Binding $peerAddress)){continue}
                    $tls=[BBCoopLanQA.Rendezvous]::Server($peerSocket,$certificate)
                    $request=[BBCoopLanQA.Rendezvous]::Read($tls)
                    if ($request -cne "BBLAN-REQUEST1;room=$room;build=$build"){continue}
                    if($resumeMode){
                        [BBCoopLanQA.Rendezvous]::Write($tls,(New-CoopLanResumeGrant $room $build $checkpoint $session))
                        $ack=[BBCoopLanQA.Rendezvous]::Read($tls)
                        if($ack -cnotmatch ('^BBLAN-RESUME-ACK1;room='+$room+';save=[A-F0-9]{64}\z')){continue}
                    } else {
                        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-GRANT1;room=$room;build=$build;world=$world;bootstrap=$boot;session=$session")
                        $ack=[BBCoopLanQA.Rendezvous]::Read($tls)
                        if($ack -cne "BBLAN-ACK1;room=$room"){continue}
                    }
                    $chosen=@{Local=$item.Binding.Local.ToString();Peer=$peerAddress.ToString()}
                    break
                } catch {
                    if($probe){"BB_LAN_PROBE_PEER_REFUSED $($_.Exception.Message)"}
                } finally {
                    if($tls){$tls.Dispose()}
                    $peerSocket.Dispose()
                }
            }
            if(!$chosen){Start-Sleep -Milliseconds 100}
        }
        if(!$chosen){throw '���� �� ������稫��. �஢����, �� ��� �� � ����� �����쭮� �� � ���ᨨ ᮢ������.'}
    } finally {
        foreach($item in $ready){$item.Server.Stop();if($item.Broadcaster){$item.Broadcaster.Dispose()}}
        $certificate.Dispose()
    }
    if($probe){'BB_LAN_PROBE_HOST=PASS TLS handoff acknowledged';return}
    'BB_LAN_PEER_JOINED'
    if($resumeMode){
        $env:BBCOOP_SESSION_KEY=$session
        try{
            & (Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1') -Role A -SessionTag $checkpoint.SessionTag -SessionBuild $build -ExpectedSnapshot $checkpoint.Snapshot -LocalIPv4 $chosen.Local -PeerIPv4 $chosen.Peer -Port $script:BBCoopLanGamePort -Private -Visible @anchorArg
        }finally{Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}
        return
    }
    $opts=@{
        Role='A';LocalIPv4=$chosen.Local;PeerIPv4=$chosen.Peer;BootstrapPort=$script:BBCoopLanBootstrapPort
        GamePort=$script:BBCoopLanGamePort;SourceRun=$src;ExpectedBundleFingerprint=$build;SessionTag=$room
        Visible=$true;ManualDemo=$manual;JourneyAgreementDemo=$true
    }
    $env:BBCOOP_BOOTSTRAP_KEY=$boot
    $env:BBCOOP_SESSION_KEY=$session
    try{& $launcher @opts @anchorArg}finally{
        Remove-Item Env:\BBCOOP_BOOTSTRAP_KEY,Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue
    }
    return
}

$offer=Read-CoopLanBeacon ([Text.Encoding]::ASCII.GetBytes($Beacon))
if(!$offer -or $offer.Build -cne $build){throw '�� ��� ��ᮢ���⨬� � ��襩 ᡮમ� ��� ������� 㦥 ������⢨⥫쭮.'}
$address=[Net.IPAddress]::None
if(![Net.IPAddress]::TryParse($Peer,[ref]$address) -or $address.ToString() -cne $Peer){throw '������ ���� 㧫�.'}
if($probe){
    if(![Net.IPAddress]::IsLoopback($address) -or !$ProbePort){throw 'Probe accepts loopback and an explicit ephemeral port only.'}
    $binding=@{Local=[Net.IPAddress]::Loopback}
    $port=$ProbePort
}else{
    $binding=Find-CoopLanBinding $address
    if(!$binding){throw '���� �� � ⮩ �� �����쭮� �����.'}
    $port=$script:BBCoopLanControlPort
}
$tcp=[BBCoopLanQA.Rendezvous]::Connect($binding.Local,$address,$port)
$tls=$null
try{
    $expected=if($RejectTestPin){'0'*64}else{$offer.Pin}
    $tls=[BBCoopLanQA.Rendezvous]::Client($tcp,$expected)
    [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-REQUEST1;room=$($offer.Room);build=$build")
    $reply=[BBCoopLanQA.Rendezvous]::Read($tls)
    if($offer.Resume){
        $resume=Read-CoopLanResumeGrant $reply $offer.Room $build
        if(!$resume){throw '���� �� ���⢥न� ��� �த�������.'}
        if($probe){
            $localSave=[pscustomobject]@{Role='B';SessionTag='4'*32;SessionBuild=$build;WorldHash='2'*64;
                Snapshot='F1;seed=20261206;seq=9;tick=1;roster=1;command=10;host=0,0,1,0';Sha256='7'*64}
        }else{
            $localSave=& (Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1') -Role B -SessionTag $resume.Tag -SessionBuild $build
        }
        if(!(Test-CoopLanResumePair $resume $localSave)){throw '�� �⮬ �� ��� ⮩ �� �窨 ������⨢��� ��ᨨ.'}
        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-RESUME-ACK1;room=$($offer.Room);save=$($localSave.Sha256)")
    } else {
        $grant=Read-CoopLanHandoff $reply $offer.Room $build
        if(!$grant){throw '���� �� �뤠� ����ன�� ��� ��࠭��� ����.'}
        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-ACK1;room=$($offer.Room)")
    }
}finally{
    if($tls){$tls.Dispose()}
    $tcp.Dispose()
}
if($probe){'BB_LAN_PROBE_GUEST=PASS matching certificate and protected session settings';return}
'BB_LAN_GUEST_AUTHORIZED'
if($offer.Resume){
    $env:BBCOOP_SESSION_KEY=$resume.Key
    try{
        & (Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1') -Role B -SessionTag $resume.Tag -SessionBuild $build -ExpectedSnapshot $resume.Snapshot -LocalIPv4 $binding.Local.ToString() -PeerIPv4 $Peer -Port $script:BBCoopLanGamePort -Private -Visible @anchorArg
    }finally{Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}
    return
}
$opts=@{
    Role='B';LocalIPv4=$binding.Local.ToString();PeerIPv4=$Peer;BootstrapPort=$script:BBCoopLanBootstrapPort
    GamePort=$script:BBCoopLanGamePort;WorldSha256=$grant.World;ExpectedBundleFingerprint=$build;SessionTag=$offer.Room
    Visible=$true;ManualDemo=$manual;JourneyAgreementDemo=$true
}
$env:BBCOOP_BOOTSTRAP_KEY=$grant.Bootstrap
$env:BBCOOP_SESSION_KEY=$grant.Session
try{& $launcher @opts @anchorArg}finally{
    Remove-Item Env:\BBCOOP_BOOTSTRAP_KEY,Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue
}
