[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{32}$')][string]$SessionTag,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{64}$')][string]$SessionBuild,
    [Parameter(Mandatory=$true)][string]$ExpectedSnapshot,
    [Parameter(Mandatory=$true)][string]$LocalIPv4,
    [Parameter(Mandatory=$true)][string]$PeerIPv4,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$Port,
    [switch]$Private,
    [switch]$Visible,
    [switch]$TrophyShadowQA,[switch]$MarketShadowQA,
    [string]$LocalPartnerRun,
    [ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd
)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$roleRoot=Join-Path $b 'role-qa'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
if ($env:BBCOOP_SESSION_KEY -cnotmatch '^[A-Fa-f0-9]{64}$'){throw 'Verified resume handshake must provide its temporary game key.'}
$get=Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1'
if(($TrophyShadowQA -or $MarketShadowQA) -and $Private){throw 'Trophy shadow cannot open in a private LAN session.'}
$save=& $get -Role $Role -SessionTag $SessionTag -SessionBuild $SessionBuild -AllowLoopbackFixture:(!$Private) -AllowTrophyShadowFixture:$TrophyShadowQA -AllowMarketShadowFixture:$MarketShadowQA
if($save.Snapshot -cne $ExpectedSnapshot){throw 'Both players must open the same agreed world snapshot.'}
$scope=if($Private){'private'}else{'loopback'}
$liveMenu=Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker') -PathType Leaf
if($liveMenu -and !$Private){throw 'The shipping co-op launcher only joins private LAN peers.'}
$probe=Join-Path $b $(if($liveMenu){'bb-coop-lan-route.exe'}else{'bb-coop-peer-probe-qa.exe'})
$check=if($liveMenu){@(& $probe $LocalIPv4 $PeerIPv4 2>&1)}else{@(& $probe validate $scope $LocalIPv4 $PeerIPv4 $Port 2>&1)}
if($LASTEXITCODE -ne 0 -or ($check -join ' ') -notmatch $(if($liveMenu){'BB_COOP_LAN_ROUTE=PASS'}else{'BB_PEER_PROBE_SCOPE=PASS'})){throw 'Resume endpoints are outside the verified network.'}
$existing=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue)
if($LocalPartnerRun){
    if($Role -cne 'B' -or $Private){throw 'An existing local partner belongs only to the loopback guest test.'}
    $other=(Resolve-Path -LiteralPath $LocalPartnerRun).ProviderPath
    if((Split-Path -Parent $other) -cne $roleRoot){throw 'Expected an isolated local partner.'}
    $m=Get-Content -Raw -LiteralPath (Join-Path $other 'manifest.json')|ConvertFrom-Json
    $dll=Join-Path $other 'bb-coop-bridge.dll'
    if($m.run -cne $other -or $m.role -cne 'A' -or !$m.resume -or $m.private -or
       $m.sessionTag -cne $SessionTag -or $m.sessionBuild -cne $SessionBuild -or $m.snapshot -cne $ExpectedSnapshot -or
       $m.local -cne $PeerIPv4 -or $m.peer -cne $LocalIPv4 -or $m.port -ne $Port -or $m.testExe -cne $exe -or
       $existing.Count -ne 1 -or $existing[0].Id -ne $m.pid -or $existing[0].Path -cne $exe -or
       @($existing[0].Modules|Where-Object FileName -CEq $dll).Count -ne 1){throw 'Existing game is not the matching prepared host.'}
} elseif($existing.Count -ne 0){throw 'Close existing Battle Brothers windows before opening a saved co-op session.'}
if(!$AnchorHwnd){
    $chat=Get-Process ChatGPT | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
    if(!$chat){throw 'Open the co-op lobby before restarting the game.'}
    $AnchorHwnd=[string]$chat.MainWindowHandle
}
& (Join-Path $b 'bb-coop-desktop-check.exe') $AnchorHwnd
if($LASTEXITCODE -ne 0){throw 'Desktop anchor check failed.'}

$leaf='{0}-{1}-{2}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'),$Role,([guid]::NewGuid().ToString('N').Substring(0,8))
$run=Join-Path $roleRoot $leaf
$folder=Join-Path $run 'profile\Documents\Battle Brothers\savegames'
$null=New-Item -Path $folder -ItemType Directory -Force
$to=Join-Path $folder "bbcoop_qa_campaign_journey_$Role.sav"
Copy-Item -LiteralPath $save.Save -Destination $to
if((Get-FileHash -LiteralPath $to).Hash -cne $save.Sha256){throw 'Saved role changed before staging.'}
$dll=Join-Path $run 'bb-coop-bridge.dll'
Copy-Item -LiteralPath (Join-Path $b 'bb-coop-bridge.dll') -Destination $dll
$mod=Join-Path $run 'mod'
& (Join-Path $PSScriptRoot 'copy_bbcoop_runtime_scripts_qa.ps1') (Join-Path $b 'campaign-result-rejoin-mod') $mod
& (Join-Path $PSScriptRoot 'set_bbcoop_checkpoint_menu_qa.ps1') (Join-Path $mod 'scripts\states\main_menu_state.nut') 'bbcoop_qa_campaign_journey'
$previewResume=Join-Path $PSScriptRoot 'scoped-preview-resume.marker'
$coldWorld=Join-Path $mod 'scripts\states\world_state.nut'
$hour=1
if(Test-Path -LiteralPath $previewResume -PathType Leaf){
    if((Get-Item -LiteralPath $previewResume).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($previewResume).Trim() -cne 'BB-COOP-SCOPED-RESUME-1'){
        throw 'The packaged co-op resume marker does not match.'
    }
    if($ExpectedSnapshot -cnotmatch ';tick=(0|[1-9][0-9]{0,4});' -or [int]$Matches[1] -gt 87840){
        throw 'The saved logical clock is outside the supported bound.'
    }
    $hour=[int]$Matches[1]
    foreach($leaf in @('coop_scoped_survivor_state.nut','coop_tactical_gear_result.nut','coop_tactical_kit_state.nut','coop_cold_clock_restore.nut')){
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$leaf") -Destination (Join-Path $mod "scripts\$leaf") -Force
    }
    if($liveMenu){
        # Saved roles use the smaller rejoin overlay. The authenticated
        # encounter decoder is also needed by the market-era map and contract
        # UI before a new fight is opened.
        foreach($leaf in @('coop_encounter_snapshot.nut','coop_hostile_troop_manifest.nut')){
            $from=Join-Path $PSScriptRoot "src\scripts\$leaf"
            $to=Join-Path $mod "scripts\$leaf"
            if((Get-Item -LiteralPath $from).Attributes -band [IO.FileAttributes]::ReparsePoint){
                throw 'Unexpected v9 resume module.'
            }
            if(Test-Path -LiteralPath $to){
                if((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'Existing v9 resume decoder differs from the verified bundle.'
                }
            }else{[IO.File]::Copy($from,$to,$false)}
        }
    }
    & (Join-Path $PSScriptRoot 'update_campaign_shared_pause_ui_qa.ps1') $coldWorld
    if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-wanderers.marker')){
        $inventory=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_wanderers_files_qa.ps1'))
        if($inventory.Count -ne 4){throw 'The packaged map observation inventory is incomplete.'}
        & (Join-Path $PSScriptRoot 'update_campaign_live_wanderers_overlay_qa.ps1') $mod
    }
    & (Join-Path $PSScriptRoot 'update_campaign_scoped_resume_cold_qa.ps1') $coldWorld $ExpectedSnapshot $save.LocalTile
    if($liveMenu){
        & (Join-Path $PSScriptRoot 'stage_bbcoop_live_trophy_resume.ps1') -Mod $mod
        & (Join-Path $PSScriptRoot 'stage_bbcoop_live_ui.ps1') -Mod $mod -Cold
        $speedMarker=Join-Path $PSScriptRoot 'scoped-v9-shared-speed.marker'
        if(Test-Path -LiteralPath $speedMarker -PathType Leaf){
            $speed=Get-Item -LiteralPath $speedMarker
            if(($speed.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
               [IO.File]::ReadAllText($speed.FullName).Trim() -cne 'BB-COOP-SHARED-SPEED-QA-1'){
                throw 'Unexpected shared-speed QA marker on restart'
            }
            & (Join-Path $PSScriptRoot 'stage_bbcoop_calendar_preview.ps1') -Mod $mod -Cold
            & (Join-Path $PSScriptRoot 'stage_bbcoop_shared_speed_role_qa.ps1') -Mod $mod
        }
    }
}else{
    & (Join-Path $PSScriptRoot 'update_campaign_shared_patrol_cold_overlay_qa.ps1') $coldWorld
}
$flags=@(
    'this.getroottable().CoopQAColdFourGuest <- true;'
    'this.getroottable().CoopQAColdVerifyNativeLoot <- true;'
    'this.getroottable().CoopQAColdVerifyWorldOpponentAbsent <- true;'
    'this.getroottable().CoopQAColdRestoreGear <- true;'
)
if($hour -gt 0){$flags+="this.getroottable().CoopQAColdRestoreLogicalHour <- $hour;"}
$flags | Add-Content -LiteralPath (Join-Path $mod 'scripts\config\coop_qa_autostart.nut') -Encoding utf8
if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-net-ai-preview.marker') -PathType Leaf){
    & (Join-Path $PSScriptRoot 'stage_bbcoop_stock_net_rng_preview.ps1') -Mod $mod
}
$opts=if($Role -ceq 'A'){
    $allow=$Private.ToString().ToLowerInvariant()
    @('mode=host','seed=20261206',"port=$Port","bind_ipv4=$LocalIPv4","allow_lan=$allow","peer_ipv4=$PeerIPv4",'peer_watch=true','secret_env=BBCOOP_SESSION_KEY')
}else{
    @('mode=join','seed=20261206',"port=$Port",'local_port=0',"host=$PeerIPv4","bind_ipv4=$LocalIPv4",'peer_watch=true','secret_env=BBCOOP_SESSION_KEY')
}
$opts|Set-Content -LiteralPath (Join-Path $run 'coop-session.cfg') -Encoding ascii
$argsForLaunch=@($root,$dll,'--launch','--anchor-hwnd',$AnchorHwnd)
if(!$Visible){$argsForLaunch+='--minimized'}
& (Join-Path $b 'bb-coop-launcher.exe') @argsForLaunch
if($LASTEXITCODE -ne 0){throw 'Isolated resume process could not start.'}
$process=$null
for($attempt=0;$attempt -lt 60 -and !$process;$attempt++){
    $process=Get-Process BattleBrothers -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -ceq $exe -and @($_.Modules|Where-Object FileName -CEq $dll).Count -eq 1
    } | Select-Object -First 1
    if(!$process){Start-Sleep -Milliseconds 250}
}
if(!$process){throw 'Could not identify the opened role by its isolated bridge.'}
@{run=$run;role=$Role;pid=$process.Id;testExe=$exe;private=[bool]$Private;resume=$true;
    sessionTag=$SessionTag;sessionBuild=$SessionBuild;snapshot=$ExpectedSnapshot;
    port=$Port;local=$LocalIPv4;peer=$PeerIPv4;sourceRoleRun=$save.Run;sourceSaveHash=$save.Sha256} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run 'manifest.json') -Encoding utf8
"BB_RESUME_ROLE_RUN=$run"
