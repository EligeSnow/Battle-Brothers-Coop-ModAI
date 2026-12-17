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
$buildRoot=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build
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
    if(!@(Get-CoopLanBinding).Count){throw 'Нет готового локального IPv4 для поиска игр.'}
    if($prebuilt){'BB_LAN_SIMPLE_READY=PASS prepared source and network adapter; no connection'}
    else{'BB_LAN_SIMPLE_READY=PASS initial QA world is generated on first Host; no connection'}
    return
}
Add-Type -Path (Join-Path $PSScriptRoot 'src\session\lan_rendezvous_qa.cs')
$launcher=Join-Path $PSScriptRoot 'start_bbcoop_private_peer_qa.ps1'
$anchorArg=@{}
if($AnchorHwnd -and !$probe){$anchorArg.AnchorHwnd=$AnchorHwnd}
if (!$probe -and (Get-Process BattleBrothers -ErrorAction SilentlyContinue)){
    throw 'Сначала закройте обычное окно Battle Brothers, чтобы не смешать профили.'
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
        if($rows.Count -ne 1){throw 'Не удалось подготовить первый тестовый мир.'}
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
            @([pscustomobject]@{Local=[Net.IPAddress]::Parse("127.0.0.2"); Broadcast=$null; Mask=$null})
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
        if(!$ready.Count){throw 'Не удалось открыть слушатель на частном интерфейсе.'}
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
                    $udpOffset=Select-CoopLanUdpPair $item.Binding.Local -Resume:$resumeMode
                    if($null -eq $udpOffset){
                        [BBCoopLanQA.Rendezvous]::Write($tls,'BBLAN-UDP-UNAVAILABLE')
                        throw 'LAN-UDP-UNAVAILABLE'
                    }
                    if($resumeMode){
                        [BBCoopLanQA.Rendezvous]::Write($tls,(New-CoopLanResumeGrant $room $build $checkpoint $session $udpOffset))
                        $ack=[BBCoopLanQA.Rendezvous]::Read($tls)
                        if($ack -cnotmatch ('^BBLAN-RESUME-ACK1;room='+$room+';save=[A-F0-9]{64}\z')){continue}
                    } else {
                        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-GRANT1;room=$room;build=$build;world=$world;bootstrap=$boot;session=$session"+$(if($udpOffset){";udp=$udpOffset"}))
                        $ack=[BBCoopLanQA.Rendezvous]::Read($tls)
                        if($ack -cne "BBLAN-ACK1;room=$room"){continue}
                    }
                    $chosen=@{Local=$item.Binding.Local.ToString();Peer=$peerAddress.ToString();UdpOffset=$udpOffset}
                    break
                } catch {
                    if($_.Exception.Message -ceq 'LAN-UDP-UNAVAILABLE'){throw}
                    if($probe){"BB_LAN_PROBE_PEER_REFUSED $($_.Exception.Message)"}
                } finally {
                    if($tls){$tls.Dispose()}
                    $peerSocket.Dispose()
                }
            }
            if(!$chosen){Start-Sleep -Milliseconds 100}
        }
        if(!$chosen){throw 'Никто не подключился. Проверьте, что оба ПК в одной локальной сети и версии совпадают.'}
    } finally {
        foreach($item in $ready){$item.Server.Stop();if($item.Broadcaster){$item.Broadcaster.Dispose()}}
        $certificate.Dispose()
    }
    if($probe){"BB_LAN_PROBE_UDP_OFFSET=$($chosen.UdpOffset)";'BB_LAN_PROBE_HOST=PASS TLS handoff acknowledged';return}
    'BB_LAN_PEER_JOINED'
    if($resumeMode){
        $env:BBCOOP_SESSION_KEY=$session
        try{
            & (Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1') -Role A -SessionTag $checkpoint.SessionTag -SessionBuild $build -ExpectedSnapshot $checkpoint.Snapshot -LocalIPv4 $chosen.Local -PeerIPv4 $chosen.Peer -Port ($script:BBCoopLanGamePort+$chosen.UdpOffset) -Private -Visible @anchorArg
        }finally{Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}
        return
    }
    $opts=@{
        Role='A';LocalIPv4=$chosen.Local;PeerIPv4=$chosen.Peer;BootstrapPort=($script:BBCoopLanBootstrapPort+$chosen.UdpOffset)
        GamePort=($script:BBCoopLanGamePort+$chosen.UdpOffset);SourceRun=$src;ExpectedBundleFingerprint=$build;SessionTag=$room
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
if(!$offer -or $offer.Build -cne $build){throw 'Эта игра несовместима с вашей сборкой или объявление уже недействительно.'}
$address=[Net.IPAddress]::None
if(![Net.IPAddress]::TryParse($Peer,[ref]$address) -or $address.ToString() -cne $Peer){throw 'Неверный адрес узла.'}
if($probe){
    if(!$address.Equals([Net.IPAddress]::Parse("127.0.0.2")) -or !$ProbePort){throw 'Probe accepts loopback and an explicit ephemeral port only.'}
    $binding=@{Local=[Net.IPAddress]::Loopback}
    $port=$ProbePort
}else{
    $binding=Find-CoopLanBinding $address
    if(!$binding){throw 'Хост не в той же локальной подсети.'}
    $port=$script:BBCoopLanControlPort
}
$tcp=[BBCoopLanQA.Rendezvous]::Connect($binding.Local,$address,$port)
$tls=$null
try{
    $expected=if($RejectTestPin){'0'*64}else{$offer.Pin}
    $tls=[BBCoopLanQA.Rendezvous]::Client($tcp,$expected)
    [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-REQUEST1;room=$($offer.Room);build=$build")
    $reply=[BBCoopLanQA.Rendezvous]::Read($tls)
    if($reply -ceq 'BBLAN-UDP-UNAVAILABLE'){throw 'LAN-UDP-UNAVAILABLE'}
    if($offer.Resume){
        $resume=Read-CoopLanResumeGrant $reply $offer.Room $build
        if(!$resume){throw 'Хост не подтвердил точку продолжения.'}
        if($probe){
            $localSave=[pscustomobject]@{Role='B';SessionTag='4'*32;SessionBuild=$build;WorldHash='2'*64;
                Snapshot='F1;seed=20261206;seq=9;tick=1;roster=1;command=10;host=0,0,1,0';Sha256='7'*64}
        }else{
            $localSave=& (Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1') -Role B -SessionTag $resume.Tag -SessionBuild $build
        }
        if(!(Test-CoopLanResumePair $resume $localSave)){throw 'На этом ПК нет той же точки кооперативной сессии.'}
        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-RESUME-ACK1;room=$($offer.Room);save=$($localSave.Sha256)")
    } else {
        $grant=Read-CoopLanHandoff $reply $offer.Room $build
        if(!$grant){throw 'Хост не выдал настройки для выбранной игры.'}
        [BBCoopLanQA.Rendezvous]::Write($tls,"BBLAN-ACK1;room=$($offer.Room)")
    }
}finally{
    if($tls){$tls.Dispose()}
    $tcp.Dispose()
}
if($probe){$offset=if($offer.Resume){$resume.UdpOffset}else{$grant.UdpOffset};"BB_LAN_PROBE_UDP_OFFSET=$offset";'BB_LAN_PROBE_GUEST=PASS matching certificate and protected session settings';return}
'BB_LAN_GUEST_AUTHORIZED'
if($offer.Resume){
    $env:BBCOOP_SESSION_KEY=$resume.Key
    try{
        & (Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1') -Role B -SessionTag $resume.Tag -SessionBuild $build -ExpectedSnapshot $resume.Snapshot -LocalIPv4 $binding.Local.ToString() -PeerIPv4 $Peer -Port ($script:BBCoopLanGamePort+$resume.UdpOffset) -Private -Visible @anchorArg
    }finally{Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}
    return
}
$opts=@{
    Role='B';LocalIPv4=$binding.Local.ToString();PeerIPv4=$Peer;BootstrapPort=($script:BBCoopLanBootstrapPort+$grant.UdpOffset)
    GamePort=($script:BBCoopLanGamePort+$grant.UdpOffset);WorldSha256=$grant.World;ExpectedBundleFingerprint=$build;SessionTag=$offer.Room
    Visible=$true;ManualDemo=$manual;JourneyAgreementDemo=$true
}
$env:BBCOOP_BOOTSTRAP_KEY=$grant.Bootstrap
$env:BBCOOP_SESSION_KEY=$grant.Session
try{& $launcher @opts @anchorArg}finally{
    Remove-Item Env:\BBCOOP_BOOTSTRAP_KEY,Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue
}
