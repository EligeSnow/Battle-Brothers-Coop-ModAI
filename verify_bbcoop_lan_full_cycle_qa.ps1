[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourceRun,[switch]$WithoutGame,[ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'src\session\lan_rendezvous_qa.cs')
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$src=(Resolve-Path -LiteralPath $SourceRun).ProviderPath
if ((Split-Path -Parent $src) -cne (Join-Path $build 'qa-runs') -or
    ((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Only an isolated QA source run may be used.'
}
if (!$WithoutGame -and (Get-Process BattleBrothers -ErrorAction SilentlyContinue)) {
    throw 'An existing Battle Brothers window must not be used by this test.'
}
$null=& (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $src
$fingerprint=& (Join-Path $PSScriptRoot 'get_bbcoop_build_fingerprint.ps1') -JourneyAgreementDemo
if($fingerprint -cnotmatch '^BB_COMPAT_FINGERPRINT=[A-F0-9]{64}$'){throw 'Cannot determine test build identity.'}
$buildHash=$fingerprint.Substring('BB_COMPAT_FINGERPRINT='.Length)
$world=Join-Path $src 'A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
$worldHash=(Get-FileHash -LiteralPath $world).Hash
$room=[guid]::NewGuid().ToString('N').ToUpperInvariant()
$wire=[BBCoopLanQA.Rendezvous]::LoopbackFixture($worldHash,$room,$buildHash)
$grant=Read-CoopLanHandoff $wire $room $buildHash
if(!$grant -or $grant.World -cne $worldHash){throw 'Protected handoff did not identify this source world.'}

function ReadRoleRun($out){
    $rows=@($out | Where-Object {$_ -is [string] -and $_.StartsWith('BB_ROLE_RUN=',[StringComparison]::Ordinal)})
    if($rows.Count -ne 1){throw 'Expected one QA role run.'}
    $r=$rows[0].Substring('BB_ROLE_RUN='.Length)
    if((Split-Path -Parent $r) -cne (Join-Path $build 'role-qa')){throw 'Wrong test role directory.'}
    $r
}
function CloseRole($r){
    if(!$r){return}
    $m=Get-Content -Raw -LiteralPath (Join-Path $r 'manifest.json')|ConvertFrom-Json
    $exe=Join-Path $root 'win32\BattleBrothers.exe'
    if($m.run -cne $r -or $m.testExe -cne $exe -or $m.private -or !$m.journeyAgreementDemo){
        throw 'Not an isolated loopback integration role.'
    }
    $q=Get-Process -Id $m.pid -ErrorAction SilentlyContinue
    if(!$q){return}
    $dll=Join-Path $r 'bb-coop-bridge.dll'
    if($q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEq $dll).Count -ne 1){
        throw 'Refusing to close a process without its exact isolated bridge.'
    }
    $null=$q.CloseMainWindow()
    if(!$q.WaitForExit(7000)){throw 'Only the verified test client was asked to close.'}
}
$oldBoot=$env:BBCOOP_BOOTSTRAP_KEY
$oldSession=$env:BBCOOP_SESSION_KEY
$a=$null;$b=$null
try{
    $env:BBCOOP_BOOTSTRAP_KEY=$grant.Bootstrap
    $env:BBCOOP_SESSION_KEY=$grant.Session
    $transfer=@(& (Join-Path $PSScriptRoot 'start_bootstrap_transfer_qa.ps1') -SourceRun $src -SplitLoopback -UseExistingBootstrapKey)
    $row=@($transfer | Where-Object {$_ -is [string] -and $_.StartsWith('BB_BOOTSTRAP_RECEIVED=',[StringComparison]::Ordinal)})
    if($row.Count -ne 1){throw 'Authenticated transfer did not return one verified image.'}
    $guest=$row[0].Substring('BB_BOOTSTRAP_RECEIVED='.Length)
    if((Get-FileHash -LiteralPath $guest).Hash -cne $worldHash){throw 'Received world does not match the protected grant.'}
    'BB_SIMPLE_LAN_WORLD=PASS protected settings led to an authenticated game image'
    if($WithoutGame){return}
    $socket=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
    $port=$socket.Client.LocalEndPoint.Port
    $socket.Dispose()
    $role=Join-Path $PSScriptRoot 'start_bbcoop_role_qa.ps1'
    $anchor=@{};if($AnchorHwnd){$anchor.AnchorHwnd=$AnchorHwnd}
    $a=ReadRoleRun @(& $role -Role A -WorldImage $world -WorldSha256 $worldHash -LocalIPv4 '127.0.0.2' -PeerIPv4 '127.0.0.1' -Port $port -JourneyAgreementDemo -SessionTag $room -SessionBuild $buildHash @anchor)
    $b=ReadRoleRun @(& $role -Role B -WorldImage $guest -WorldSha256 $worldHash -LocalIPv4 '127.0.0.1' -PeerIPv4 '127.0.0.2' -Port $port -LocalPartnerRun $a -JourneyAgreementDemo -SessionTag $room -SessionBuild $buildHash @anchor)
    foreach($r in $a,$b){
        $m=Get-Content -Raw -LiteralPath (Join-Path $r 'manifest.json')|ConvertFrom-Json
        if($m.sessionTag -cne $room -or $m.sessionBuild -cne $buildHash){
            throw 'Isolated role did not record the same agreed lobby identity.'
        }
    }
    $end=(Get-Date).AddSeconds(125)
    do{
        $witness=@()
        foreach($tuple in @(@('A',$a),@('B',$b))){
            $s=$tuple[0];$folder=Join-Path $tuple[1] 'profile\Documents\Battle Brothers'
            $logPath=Join-Path $folder 'log.html'
            if(!(Test-Path -LiteralPath $logPath)){continue}
            $h=Get-Content -Raw -LiteralPath $logPath -ErrorAction SilentlyContinue
            if($h -match 'COOP_QA_CAMPAIGN_TACTICAL_FAILED[^<]*|COOP_QA_BOOTSTRAP_FAILED[^<]*|Script Error'){throw $Matches[0]}
            $return=[regex]::Matches($h,"COOP_QA_CAMPAIGN_RETURN role=party_$s ")
            $stamp=[regex]::Matches($h,"COOP_QA_CAMPAIGN_JOURNEY_FRONTIER role=party_$s (F1;[^<]+)(?=<)")
            $hidden=[regex]::Matches($h,"COOP_QA_CAMPAIGN_WORLD_HIDDEN role=party_$s(?=<)")
            $patrol=[regex]::Matches($h,"COOP_QA_CAMPAIGN_PATROL_COMPLETE role=party_$s ")
            $saved=Join-Path $folder "savegames\bbcoop_qa_campaign_journey_$s.sav"
            if($hidden.Count -eq 1 -and $return.Count -eq 1 -and $hidden[0].Index -lt $return[0].Index -and $patrol.Count -eq 1 -and $stamp.Count -eq 1 -and
               $return[0].Index -lt $stamp[0].Index -and (Test-Path -LiteralPath $saved -PathType Leaf)){
                $witness+=$stamp[0].Groups[1].Value
            }
        }
        if($witness.Count -eq 2){break}
        Start-Sleep -Seconds 2
    }while((Get-Date) -lt $end)
    if($witness.Count -ne 2 -or $witness[0] -cne $witness[1]){
        throw 'Both isolated games did not reach the same agreed post-battle save.'
    }
    "BB_SIMPLE_LAN_ROLE_A=$a"
    "BB_SIMPLE_LAN_ROLE_B=$b"
    'BB_SIMPLE_LAN_FULL_CYCLE=PASS secure handoff, world transfer, common battle and separate agreed saves'
}finally{
    if($null -eq $oldBoot){Remove-Item Env:\BBCOOP_BOOTSTRAP_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_BOOTSTRAP_KEY=$oldBoot}
    if($null -eq $oldSession){Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_SESSION_KEY=$oldSession}
    CloseRole $b
    CloseRole $a
}
