[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$StagedPair,[switch]$ProtectedLobby,[ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$roleRoot=Join-Path $layout.Build 'role-qa'
& (Join-Path $PSScriptRoot 'verify_bbcoop_tagged_checkpoint_qa.ps1') -StagedPair $StagedPair
$m=Get-Content -Raw -LiteralPath (Join-Path $StagedPair 'manifest.json') | ConvertFrom-Json
$get=Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1'
$a=& $get -Role A -SessionTag $m.sessionTag -SessionBuild $m.sessionBuild -AllowLoopbackFixture
$b=& $get -Role B -SessionTag $m.sessionTag -SessionBuild $m.sessionBuild -AllowLoopbackFixture
if ($a.Snapshot -cne $b.Snapshot) {throw 'Cannot agree on one saved world.'}
$socket=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
$port=$socket.Client.LocalEndPoint.Port
$socket.Dispose()
$old=$env:BBCOOP_SESSION_KEY
if ($ProtectedLobby) {
    . (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
    Add-Type -Path (Join-Path $PSScriptRoot 'src\session\lan_rendezvous_qa.cs')
    $room=[Guid]::NewGuid().ToString('N').ToUpperInvariant()
    $wire=[BBCoopLanQA.Rendezvous]::LoopbackResumeFixture($a.WorldHash,$room,$m.sessionBuild,$m.sessionTag,$a.Snapshot,$b.Sha256)
    $offer=Read-CoopLanResumeGrant $wire $room $m.sessionBuild
    if (!(Test-CoopLanResumePair $offer $b)) {throw 'Protected handoff did not match the saved guest checkpoint.'}
    $env:BBCOOP_SESSION_KEY=$offer.Key
    'BB_LAN_RESUME_PREFLIGHT=PASS same checkpoint across protected handoff'
} else {
    $env:BBCOOP_SESSION_KEY=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
}
$start=Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1'
$runs=@{}
function ReadResume($lines) {
    $items=@($lines|Where-Object {$_ -is [string] -and $_.StartsWith('BB_RESUME_ROLE_RUN=',[StringComparison]::Ordinal)})
    if ($items.Count -ne 1){throw 'Expected one isolated resume role.'}
    $r=$items[0].Substring('BB_RESUME_ROLE_RUN='.Length)
    if ((Split-Path -Parent $r) -cne $roleRoot){
        throw 'Unexpected resume output folder.'
    }
    $r
}
try{
    $opts=@{SessionTag=$m.sessionTag;SessionBuild=$m.sessionBuild;ExpectedSnapshot=$a.Snapshot;Port=$port}
    if($AnchorHwnd){$opts.AnchorHwnd=$AnchorHwnd}
    $runs.A=ReadResume @(& $start @opts -Role A -LocalIPv4 '127.0.0.2' -PeerIPv4 '127.0.0.1')
    $runs.B=ReadResume @(& $start @opts -Role B -LocalIPv4 '127.0.0.1' -PeerIPv4 '127.0.0.2' -LocalPartnerRun $runs.A)
    $end=(Get-Date).AddSeconds(90)
    do{
        $count=0
        foreach($s in 'A','B'){
            $folder=Join-Path $runs[$s] 'profile\Documents\Battle Brothers'
            $logPath=Join-Path $folder 'log.html'
            if(!(Test-Path -LiteralPath $logPath)){continue}
            $h=Get-Content -Raw -LiteralPath $logPath -ErrorAction SilentlyContinue
            if($h -match 'Script Error|COOP_QA_CAMPAIGN_REJOIN_FAILED[^<]*'){throw $Matches[0]}
            $expected=if($s -ceq 'A'){$a}else{$b}
            $tile=$expected.LocalTile.Split(',')
            if($h -match "COOP_QA_CAMPAIGN_REJOIN role=party_$s money=\d+ roster=[A-F0-9,]+ x=$($tile[0]) y=$($tile[1])(?=<)" -and
               $h -match "COOP_QA_CAMPAIGN_REJOIN_PATROL role=party_$s [^<]+;COMPLETED" -and
               $h -match "COOP_QA_CAMPAIGN_REJOIN_GEAR role=party_$s "){
                $write=Join-Path $folder "savegames\bbcoop_qa_campaign_journey_$s.sav"
                $manifest=Get-Content -Raw -LiteralPath (Join-Path $runs[$s] 'manifest.json') | ConvertFrom-Json
                if((Get-FileHash -LiteralPath $write).Hash -cne $expected.Sha256 -or $manifest.sourceSaveHash -cne $expected.Sha256 -or
                   $manifest.sessionTag -cne $m.sessionTag -or $manifest.snapshot -cne $a.Snapshot){
                    throw "$s restored a different tagged checkpoint."
                }
                $count++
            }
        }
        if($count -eq 2){break}
        Start-Sleep -Seconds 2
    }while((Get-Date) -lt $end)
    if($count -ne 2){throw 'The two separate resume roles did not restore their own checkpoint.'}
    'BB_INDEPENDENT_ROLE_RESUME=PASS own save, position, gear and patrol on both clients'
}finally{
    if($null -eq $old){Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_SESSION_KEY=$old}
    foreach($r in $runs.Values){
        $m=Get-Content -Raw -LiteralPath (Join-Path $r 'manifest.json')|ConvertFrom-Json
        $exe=(Join-Path $layout.Root 'win32\BattleBrothers.exe')
        if($m.run -cne $r -or !$m.resume -or $m.private -or $m.testExe -cne $exe){throw 'Not a verified resume test process.'}
        $q=Get-Process -Id $m.pid -ErrorAction SilentlyContinue
        if(!$q){continue}
        $dll=Join-Path $r 'bb-coop-bridge.dll'
        if($q.Path -cne $exe -or @($q.Modules|Where-Object FileName -CEq $dll).Count -ne 1){throw 'Not closing another game.'}
        $null=$q.CloseMainWindow()
        if(!$q.WaitForExit(7000)){throw 'Only the verified resume test window was asked to close.'}
    }
}
