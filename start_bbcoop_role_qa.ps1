[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][string]$WorldImage,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$WorldSha256,
    [Parameter(Mandatory=$true)][string]$LocalIPv4,
    [Parameter(Mandatory=$true)][string]$PeerIPv4,
    [Parameter(Mandatory=$true)][ValidateRange(1,65535)][int]$Port,
    [switch]$Private,
    [string]$LocalPartnerRun,
    [switch]$Visible,
    [switch]$ReviewedScenario,
    [switch]$ManualDemo,
    [switch]$SharedPatrolDemo,
    [switch]$JourneyAgreementDemo,
    [switch]$CoopMenuDemo,
    [switch]$CoopMenuAutoPress,
    [ValidatePattern('^[0-9A-F]{32}$')][string]$SessionTag,
    [ValidatePattern('^[0-9A-F]{64}$')][string]$SessionBuild,
    [ValidatePattern('^[1-9][0-9]{0,18}$')][string]$AnchorHwnd
)

$ErrorActionPreference='Stop'
if ([bool]$SessionTag -ne [bool]$SessionBuild) {throw 'Session identity and build must be recorded together.'}
if ($CoopMenuDemo) { $JourneyAgreementDemo=$true }
if ($JourneyAgreementDemo) { $SharedPatrolDemo=$true }
if ($SharedPatrolDemo) { $ReviewedScenario=$true }
if ($CoopMenuAutoPress -and (!$CoopMenuDemo -or $Private)) {throw 'Automatic menu input is limited to loopback QA.'}
if ($CoopMenuDemo -and $Private -and !$Visible) {throw 'LAN co-op menu checking requires visible game windows.'}
if ($ManualDemo -and (!$ReviewedScenario -or !$Visible)) {throw 'Manual demo requires the reviewed visible scenario.'}
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$build=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$roleRoot=Join-Path $build 'role-qa'
$testExe=Join-Path $root 'win32\BattleBrothers.exe'
$expectedExe='9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53'
if ($env:BBCOOP_SESSION_KEY -cnotmatch '^[0-9A-Fa-f]{64}$') {
    throw 'Set the temporary 64-digit session key in this process only.'
}
function Assert-CoopAddress([string]$value) {
    $parsed=[Net.IPAddress]::None
    if ($value -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$' -or
        ![Net.IPAddress]::TryParse($value,[ref]$parsed) -or $parsed.ToString() -cne $value) {
        throw 'Use an exact IPv4 address, not a hostname, wildcard or shortened IPv4.'
    }
    $bytes=$parsed.GetAddressBytes()
    if ($bytes[3] -in @(0,255)) { throw 'Network and broadcast addresses are refused.' }
    $isPrivate=$bytes[0] -eq 10 -or
        ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) -or
        ($bytes[0] -eq 192 -and $bytes[1] -eq 168) -or
        ($bytes[0] -eq 100 -and $bytes[1] -ge 64 -and $bytes[1] -le 127)
    if (($Private -and !$isPrivate) -or (!$Private -and $bytes[0] -ne 127)) {
        throw 'The selected scope does not allow this interface.'
    }
}
if ($Private -and $LocalIPv4 -match '^26\.' -and $PeerIPv4 -match '^26\.') {
    $liveMenu=Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker') -PathType Leaf
    $probe=Join-Path $build $(if($liveMenu){'bb-coop-lan-route.exe'}else{'bb-coop-peer-probe-qa.exe'})
    $scope=if($liveMenu){@(& $probe $LocalIPv4 $PeerIPv4 2>&1)}
           else{@(& $probe validate private $LocalIPv4 $PeerIPv4 $Port 2>&1)}
    if ($LASTEXITCODE -ne 0 -or ($scope -join ' ') -notmatch $(if($liveMenu){'BB_COOP_LAN_ROUTE=PASS'}else{'BB_PEER_PROBE_SCOPE=PASS'})) {
        throw 'Radmin route not available for this role.'
    }
} else {
    Assert-CoopAddress $LocalIPv4
    Assert-CoopAddress $PeerIPv4
}
if ($LocalIPv4 -ceq $PeerIPv4) { throw 'Give each role a separate address.' }
if ((Get-FileHash -LiteralPath $testExe).Hash -cne $expectedExe) {
    throw 'Only the pinned isolated Battle Brothers GOG 1.5.0.15 executable is accepted.'
}
# The packaged PowerShell intentionally carries no CimCmdlets module.
$existing=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue)
if ($LocalPartnerRun) {
    if ($Private -or $Role -ne 'B') { throw 'A local partner is only supported for the guest in the loopback test.' }
    $other=(Resolve-Path -LiteralPath $LocalPartnerRun).ProviderPath
    if ((Split-Path -Parent $other) -cne $roleRoot) { throw 'Partner is not a disposable role run.' }
    $m=Get-Content -LiteralPath (Join-Path $other 'manifest.json') -Raw | ConvertFrom-Json
    if ($m.run -cne $other -or $m.role -cne 'A' -or $m.private -or $m.port -ne $Port -or
        $m.local -cne $PeerIPv4 -or $m.peer -cne $LocalIPv4 -or $m.worldHash -ne $WorldSha256 -or
        [bool]$m.reviewedScenario -ne [bool]$ReviewedScenario -or [bool]$m.manualDemo -ne [bool]$ManualDemo -or
        [bool]$m.sharedPatrolDemo -ne [bool]$SharedPatrolDemo -or
        [bool]$m.journeyAgreementDemo -ne [bool]$JourneyAgreementDemo -or
        [bool]$m.coopMenuDemo -ne [bool]$CoopMenuDemo -or
        [bool]$m.coopMenuAutoPress -ne [bool]$CoopMenuAutoPress -or
        [string]$m.sessionTag -cne [string]$SessionTag -or [string]$m.sessionBuild -cne [string]$SessionBuild -or
        $existing.Count -ne 1 -or $existing[0].Id -ne $m.pid -or
        $existing[0].Path -cne $testExe -or
        @($existing[0].Modules|Where-Object FileName -CEq (Join-Path $other 'bb-coop-bridge.dll')).Count -ne 1) {
        throw 'The existing game is not the matching isolated host.'
    }
} elseif ($existing.Count -ne 0) {
    throw 'Close existing Battle Brothers windows before starting a separate role.'
}

$WorldImage = (Resolve-Path -LiteralPath $WorldImage).ProviderPath
if ($Role -eq 'A') {
    $extension='\A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav'
    if (!$WorldImage.EndsWith($extension,[StringComparison]::OrdinalIgnoreCase)) { throw 'Host must use the reviewed QA save.' }
    $source=$WorldImage.Substring(0,$WorldImage.Length-$extension.Length)
    if ((Split-Path -Parent $source) -cne (Join-Path $build 'qa-runs')) { throw 'Host source is outside the isolated QA build.' }
    & (Join-Path $PSScriptRoot 'verify_campaign_save_roundtrip_qa.ps1') $source
} else {
    $dir=Split-Path -Parent $WorldImage
    if ((Split-Path -Parent $dir) -cne $build -or (Split-Path -Leaf $dir) -notlike 'bootstrap-transfer-*' -or
        (Split-Path -Leaf $WorldImage) -cne 'received-host.sav') { throw 'Guest must use the authenticated staged image.' }
    $proof=Get-Content -LiteralPath (Join-Path $dir 'receiver.log') -Raw
    if ($proof -notmatch "BOOTSTRAP_VERIFIED cipher=AES-256-GCM bytes=\d+ SHA256=$WorldSha256") {
        throw 'The receiver has no matching encrypted-bootstrap proof.'
    }
}
if ((Get-FileHash -LiteralPath $WorldImage).Hash -ne $WorldSha256) { throw 'World image hash does not match the reviewed transfer.' }
if (!$AnchorHwnd) {
    $chat=Get-Process ChatGPT | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
    if ($null -eq $chat) { throw 'Open the co-op lobby before starting a visible game.' }
    $AnchorHwnd=[string]$chat.MainWindowHandle
}
& (Join-Path $build 'bb-coop-desktop-check.exe') $AnchorHwnd
if ($LASTEXITCODE -ne 0) { throw 'Desktop anchor check failed.' }

$leaf='{0}-{1}-{2}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'),$Role,([guid]::NewGuid().ToString('N').Substring(0,8))
$run=Join-Path $roleRoot $leaf
$saveDir=Join-Path $run 'profile\Documents\Battle Brothers\savegames'
New-Item -ItemType Directory -Path $saveDir | Out-Null
$save=Join-Path $saveDir "bbcoop_qa_roundtrip_$Role.sav"
Copy-Item -LiteralPath $WorldImage -Destination $save
if ((Get-FileHash -LiteralPath $save).Hash -ne $WorldSha256) { throw 'Staged QA save changed.' }
$dll=Join-Path $run 'bb-coop-bridge.dll'
Copy-Item -LiteralPath (Join-Path $build 'bb-coop-bridge.dll') -Destination $dll
$overlay=if($ReviewedScenario){'campaign-variable-roster-mod'}else{'campaign-peer-watch-mod'}
$mod=Join-Path $run 'mod'
$files=@(& (Join-Path $PSScriptRoot 'get_bbcoop_runtime_scripts_qa.ps1') (Join-Path $build $overlay))
foreach ($entry in $files) {
    $target=Join-Path $mod ($entry.path.Replace('/','\'))
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath $entry.source -Destination $target
    if ((Get-FileHash -LiteralPath $entry.source).Hash -cne (Get-FileHash -LiteralPath $target).Hash) {
        throw 'A staged runtime script differs from the reviewed build.'
    }
}
if ($ReviewedScenario) {
    $world=Join-Path $mod 'scripts\states\world_state.nut'
    & (Join-Path $PSScriptRoot 'update_campaign_encounter_cancel_overlay_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_tactical_ownership_ui_qa.ps1') $mod
    & (Join-Path $PSScriptRoot 'update_campaign_retreat_guard_qa.ps1') $mod
    & (Join-Path $PSScriptRoot 'update_campaign_shared_pause_ui_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_harbor_sync_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_safe_startup_peer_overlay_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_settlement_preflight_overlay_qa.ps1') $mod
}
if ($SharedPatrolDemo) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_shared_patrol_qa.nut') -Destination (Join-Path $mod 'scripts\coop_shared_patrol_qa.nut')
    & (Join-Path $PSScriptRoot 'update_campaign_shared_patrol_overlay_qa.ps1') $mod
}
if ($JourneyAgreementDemo) {
    & (Join-Path $PSScriptRoot 'update_campaign_post_patrol_overlay_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_journey_checkpoint_overlay_qa.ps1') $world
    & (Join-Path $PSScriptRoot 'update_campaign_journey_agreement_overlay_qa.ps1') $world
}
if ($CoopMenuDemo) {
    $menuSource=Join-Path $root 'local\vanilla-1.5.0.15\scripts\ui\screens\menu\modules\main_menu_module.nut'
    & (Join-Path $PSScriptRoot 'update_bbcoop_main_menu_qa.ps1') $mod (Join-Path $root 'data\data_001.dat') $menuSource
    $menuFlags=Join-Path $mod 'scripts\config\coop_qa_autostart.nut'
    Add-Content -LiteralPath $menuFlags -Value 'this.getroottable().CoopQAMenuStart <- true;' -Encoding utf8
    if ($CoopMenuAutoPress) {
        Add-Content -LiteralPath $menuFlags -Value 'this.getroottable().CoopQAMenuAutoPress <- true;' -Encoding utf8
    }
}
$scopeMarker=Join-Path $PSScriptRoot 'scoped-preview-v4.marker'
if ($ReviewedScenario -and (Test-Path -LiteralPath $scopeMarker -PathType Leaf)){
    if((Get-Item -LiteralPath $scopeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($scopeMarker).Trim() -cne 'BB-COOP-SCOPED-PREVIEW-1'){
        throw 'The packaged co-op preview marker does not match.'
    }
    & (Join-Path $PSScriptRoot 'update_campaign_scoped_preview_runtime_qa.ps1') $mod
    if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-wanderers.marker')){
        $inventory=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_wanderers_files_qa.ps1'))
        if($inventory.Count -ne 4){throw 'The packaged map observation inventory is incomplete.'}
        & (Join-Path $PSScriptRoot 'update_campaign_live_wanderers_overlay_qa.ps1') $mod
    }
    $resumeMarker=Join-Path $PSScriptRoot 'scoped-preview-resume.marker'
    if(Test-Path -LiteralPath $resumeMarker -PathType Leaf){
        if((Get-Item -LiteralPath $resumeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
            [IO.File]::ReadAllText($resumeMarker).Trim() -cne 'BB-COOP-SCOPED-RESUME-1'){
            throw 'The packaged co-op resume marker does not match.'
        }
        & (Join-Path $PSScriptRoot 'update_campaign_scoped_resume_overlay_qa.ps1') (Join-Path $mod 'scripts\states\world_state.nut')
        if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker') -PathType Leaf){
            if(!$Private -or !$ManualDemo){throw 'Live v9 only starts the verified manual LAN path.'}
            & (Join-Path $PSScriptRoot 'stage_bbcoop_live_location.ps1') -Mod $mod
            & (Join-Path $PSScriptRoot 'stage_bbcoop_live_ui.ps1') -Mod $mod
            & (Join-Path $PSScriptRoot 'stage_bbcoop_live_shared_admission.ps1') -Mod $mod
            & (Join-Path $PSScriptRoot 'stage_bbcoop_live_trophies.ps1') -Mod $mod
            if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-calendar-preview.marker')){
                & (Join-Path $PSScriptRoot 'stage_bbcoop_calendar_preview.ps1') -Mod $mod
                $speedMarker=Join-Path $PSScriptRoot 'scoped-v9-shared-speed.marker'
                if(Test-Path -LiteralPath $speedMarker -PathType Leaf){
                    $speed=Get-Item -LiteralPath $speedMarker
                    if(($speed.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                       [IO.File]::ReadAllText($speed.FullName).Trim() -cne 'BB-COOP-SHARED-SPEED-QA-1'){
                        throw 'Unexpected shared-speed QA marker'
                    }
                    & (Join-Path $PSScriptRoot 'stage_bbcoop_shared_speed_role_qa.ps1') -Mod $mod
                }
            }
            if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-bag-preview.marker')){
                & (Join-Path $PSScriptRoot 'stage_bbcoop_scoped_bag_preview.ps1') -Mod $mod
                if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-stock-ability-preview.marker')){
                    & (Join-Path $PSScriptRoot 'stage_bbcoop_stock_ability_preview.ps1') -Mod $mod
                }
            }
        }
    }
}
if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-net-ai-preview.marker') -PathType Leaf){
    if(!$ReviewedScenario){throw 'Net AI preview requires the verified campaign layer'}
    & (Join-Path $PSScriptRoot 'stage_bbcoop_stock_net_rng_preview.ps1') -Mod $mod
}
if ($ManualDemo) {
    Add-Content -LiteralPath (Join-Path $mod 'scripts\config\coop_qa_autostart.nut') -Value 'this.getroottable().CoopQACampaignManualAttack <- true;' -Encoding utf8
}
if ($Role -eq 'A') {
    $enabled=if($Private){'true'}else{'false'}
    $config=@('mode=host','seed=20261206',"port=$Port","bind_ipv4=$LocalIPv4","allow_lan=$enabled",
        "peer_ipv4=$PeerIPv4",'peer_watch=true','secret_env=BBCOOP_SESSION_KEY')
} else {
    $config=@('mode=join','seed=20261206',"port=$Port",'local_port=0',"host=$PeerIPv4","bind_ipv4=$LocalIPv4",'peer_watch=true','secret_env=BBCOOP_SESSION_KEY')
}
$config | Set-Content -LiteralPath (Join-Path $run 'coop-session.cfg') -Encoding ascii
$arguments=@($root,$dll,'--launch','--anchor-hwnd',$AnchorHwnd)
if (!$Visible) { $arguments+='--minimized' }
& (Join-Path $build 'bb-coop-launcher.exe') @arguments
if ($LASTEXITCODE -ne 0) { throw 'The isolated role client did not start.' }
$oldPids=@($existing | ForEach-Object Id)
$started=@()
for($i=0;$i -lt 60 -and $started.Count -eq 0;$i++){
    $started=@(Get-Process BattleBrothers -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -ceq $testExe -and $_.Id -notin $oldPids -and
            @($_.Modules|Where-Object FileName -CEq $dll).Count -eq 1
    })
    if ($started.Count -eq 0) { Start-Sleep -Milliseconds 250 }
}
if ($started.Count -ne 1) { throw 'Could not identify exactly one new isolated role process.' }
@{run=$run;role=$Role;pid=$started[0].Id;testExe=$testExe;private=[bool]$Private;reviewedScenario=[bool]$ReviewedScenario;manualDemo=[bool]$ManualDemo;sharedPatrolDemo=[bool]$SharedPatrolDemo;journeyAgreementDemo=[bool]$JourneyAgreementDemo;coopMenuDemo=[bool]$CoopMenuDemo;coopMenuAutoPress=[bool]$CoopMenuAutoPress;sessionTag=$SessionTag;sessionBuild=$SessionBuild;
    port=$Port;local=$LocalIPv4;peer=$PeerIPv4;worldHash=$WorldSha256.ToUpperInvariant()} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run 'manifest.json') -Encoding utf8
"BB_ROLE_RUN=$run"
"BB_ROLE_PID=$($started[0].Id)"
