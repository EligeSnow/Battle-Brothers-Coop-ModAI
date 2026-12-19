[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$OverlayDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe
)
$ErrorActionPreference='Stop'
if(!$IsWindows -or $PSVersionTable.PSVersion.Major -lt 7){throw 'Use PowerShell 7 on Windows.'}
$gameStage=Join-Path $PSScriptRoot 'stage_bbcoop_owned_game_qa.ps1'
$prep=Join-Path $PSScriptRoot 'prepare_bbcoop_install_qa.ps1'
$liveMarker=Join-Path $PSScriptRoot 'scoped-v9-live.marker'
$releaseNative=Get-Content -Raw -LiteralPath (Join-Path $NativeDirectory 'manifest.json') | ConvertFrom-Json
$liveStage=Test-Path -LiteralPath $liveMarker -PathType Leaf
$releaseProperty=$releaseNative.PSObject.Properties['release_helpers']
if($liveStage -ne ($null -ne $releaseProperty -and $releaseProperty.Value -eq $true)){
    throw 'The live v9 marker and Release helpers must agree.'
}
$inputArgs=@{NativeDirectory=$NativeDirectory;OverlayDirectory=$OverlayDirectory;Recipe=$Recipe}
$prepare=& $prep @inputArgs -Action Stage
if($prepare -cnotmatch '^BB_PLAYTEST_READY_STAGE=(.+)$'){throw 'Verified co-op staging was not created.'}
$modStage=$Matches[1]
$dest=[IO.Path]::GetFullPath($OutputDirectory).TrimEnd('\')
$parent=Split-Path -Parent $dest
if(Test-Path -LiteralPath $dest){throw 'Choose a new co-op installation folder.'}
$workspace=Join-Path $parent ('.bbcoop-finalize-'+[Guid]::NewGuid().ToString('N'))
& $gameStage -GameDirectory $GameDirectory -OutputDirectory $workspace -Action StageBase
$local=Join-Path $workspace 'local'
$project=Join-Path $local 'coop-campaign-1.5.0.15'
$build=Join-Path $local 'coop-campaign-1.5.0.15-build'
$null=New-Item -ItemType Directory -Path $project,$build
$runtime=@(
    'build_bbcoop_normal_menu_qa.ps1',
    'copy_bbcoop_runtime_scripts_qa.ps1',
    'find_bbcoop_host_checkpoint_qa.ps1',
    'get_bbcoop_build_fingerprint.ps1',
    'get_bbcoop_lan_discovery_qa.ps1',
    'get_bbcoop_layout_qa.ps1',
    'get_bbcoop_playtest_launch_args_qa.ps1',
    'get_bbcoop_private_interfaces_qa.ps1',
    'get_bbcoop_private_session_keys_qa.ps1',
    'get_bbcoop_role_checkpoint_qa.ps1',
    'get_bbcoop_runtime_scripts_qa.ps1',
    'open_bbcoop_menu_route_qa.ps1',
    'prepare_bbcoop_fresh_world_qa.ps1',
    'register_bbcoop_menu_route_qa.ps1',
    'set_bbcoop_checkpoint_menu_qa.ps1',
    'src\scripts\coop_shared_patrol_qa.nut',
    'src\session\lan_rendezvous_qa.cs',
    'src\ui\coop_normal_menu.js',
    'start_bbcoop_lan_rendezvous_qa.ps1',
    'start_bbcoop_playtest_panel_qa.ps1',
    'start_bbcoop_private_peer_qa.ps1',
    'start_bbcoop_resume_role_qa.ps1',
    'start_bbcoop_role_qa.ps1',
    'start_bbcoop_simple_lan_panel_qa.ps1',
    'start_campaign_save_roundtrip_qa.ps1',
    'update_bbcoop_main_menu_qa.ps1',
    'update_campaign_encounter_cancel_overlay_qa.ps1',
    'update_campaign_tactical_ownership_ui_qa.ps1',
    'update_campaign_retreat_guard_qa.ps1',
    'update_campaign_shared_pause_ui_qa.ps1',
    'update_campaign_harbor_sync_qa.ps1',
    'update_campaign_journey_agreement_overlay_qa.ps1',
    'update_campaign_journey_checkpoint_overlay_qa.ps1',
    'update_campaign_post_patrol_overlay_qa.ps1',
    'update_campaign_safe_startup_peer_overlay_qa.ps1',
    'update_campaign_settlement_preflight_overlay_qa.ps1',
    'update_campaign_shared_patrol_cold_overlay_qa.ps1',
    'update_campaign_shared_patrol_overlay_qa.ps1',
    'verify_bbcoop_local_private_interface_qa.ps1',
    'verify_campaign_save_roundtrip_qa.ps1'
)
$scopeMarker=Join-Path $PSScriptRoot 'scoped-preview-v4.marker'
if(Test-Path -LiteralPath $scopeMarker -PathType Leaf){
    if((Get-Item -LiteralPath $scopeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($scopeMarker).Trim() -cne 'BB-COOP-SCOPED-PREVIEW-1'){
        throw 'The packaged co-op preview marker does not match.'
    }
    $runtime+=@('scoped-preview-v4.marker')+@(& (Join-Path $PSScriptRoot 'get_bbcoop_scoped_preview_files_qa.ps1'))
}
$resumeMarker=Join-Path $PSScriptRoot 'scoped-preview-resume.marker'
if(Test-Path -LiteralPath $resumeMarker -PathType Leaf){
    if(!(Test-Path -LiteralPath $scopeMarker -PathType Leaf) -or
        (Get-Item -LiteralPath $resumeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($resumeMarker).Trim() -cne 'BB-COOP-SCOPED-RESUME-1'){
        throw 'The packaged co-op resume marker does not match.'
    }
    $runtime+=@('scoped-preview-resume.marker','update_campaign_scoped_resume_overlay_qa.ps1','update_campaign_scoped_resume_cold_qa.ps1')
}
$mixedMarker=Join-Path $PSScriptRoot 'scoped-preview-mixed.marker'
if(Test-Path -LiteralPath $mixedMarker -PathType Leaf){
    if(!(Test-Path -LiteralPath $resumeMarker -PathType Leaf) -or
        (Get-Item -LiteralPath $mixedMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($mixedMarker).Trim() -cne 'BB-COOP-SCOPED-MIXED-1'){
        throw 'The packaged co-op mixed preview marker does not match.'
    }
    $runtime+='scoped-preview-mixed.marker'
}
if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-wanderers.marker')){
    if(!(Test-Path -LiteralPath $mixedMarker -PathType Leaf)){
        throw 'Map observation candidate requires the reviewed mixed preview.'
    }
    $runtime+=@('scoped-v9-wanderers.marker')+@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_wanderers_files_qa.ps1'))
}
if($liveStage){
    if(!(Test-Path -LiteralPath $mixedMarker -PathType Leaf)){throw 'Live v9 requires the scoped baseline.'}
    $list=Join-Path $PSScriptRoot 'get_bbcoop_v9_live_files.ps1'
    $inventory=@(& $list)
    if($inventory.Count -ne 58 -or @($inventory | Sort-Object -Unique).Count -ne 58 -or 'stage_bbcoop_world_role_hud.ps1' -cnotin $inventory){
        throw 'Unexpected v9 authored payload inventory.'
    }
    foreach($rel in $inventory){
        if(($rel -cnotmatch '^(?:src\\scripts\\)?[A-Za-z0-9_-]+[.](?:nut|ps1)$' -and
            $rel -cne 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut') -or
           $rel -match 'extract|fixture|probe|_qa[.]ps1$|_test[.]'){
            throw 'Unexpected original or test data in authored v9 payload.'
        }
    }
    $runtime+=@('scoped-v9-live.marker')+$inventory
}
foreach($rel in ($runtime|Sort-Object -Unique)){
    $from=Join-Path $PSScriptRoot $rel
    $info=Get-Item -LiteralPath $from
    if($info.PSIsContainer -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Unexpected runtime script file.'
    }
    $to=Join-Path $project $rel
    $null=New-Item -ItemType Directory -Force -Path (Split-Path -Parent $to)
    [IO.File]::Copy($from,$to,$false)
}
foreach($entry in (Get-ChildItem -LiteralPath $modStage -Force)){
    Move-Item -LiteralPath $entry.FullName -Destination (Join-Path $build $entry.Name)
}
# With neither vanilla source nor a save in the package, resume is offered only after actual play.
$nativePaths=@('bb-coop-bridge.dll','bb-coop-desktop-check.exe','bb-coop-launcher.exe')
if($liveStage){$nativePaths+=@('bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')}
else{$nativePaths+='bb-coop-bootstrap-wire-qa.exe'}
foreach($name in $nativePaths){
    if(!(Test-Path -LiteralPath (Join-Path $build $name) -PathType Leaf)){
        throw "The verified mod bundle is incomplete: $name"
    }
}
$marker=& (Join-Path $project 'get_bbcoop_build_fingerprint.ps1') -JourneyAgreementDemo -ManualDemo
if($marker -cnotmatch '^BB_COMPAT_FINGERPRINT=[A-F0-9]{64}$'){throw 'The assembled local bundle did not pass its compatibility check.'}
$shortcutPath=Join-Path $workspace 'Battle Brothers - Co-op.lnk'
$shell=New-Object -ComObject WScript.Shell
$launcher=$shell.CreateShortcut($shortcutPath)
$launcher.TargetPath=[Environment]::ProcessPath
$launcher.Arguments='-NoLogo -NoProfile -STA -WindowStyle Hidden -File "'+(Join-Path $dest 'local\coop-campaign-1.5.0.15\start_bbcoop_simple_lan_panel_qa.ps1')+'"'
$launcher.WorkingDirectory=$dest
$launcher.Description='Battle Brothers: Local Co-op playtest'
$launcher.IconLocation=(Join-Path $dest 'win32\BattleBrothers.exe')+',0'
$launcher.Save()
[IO.Directory]::Move($workspace,$dest)
"BB_SETUP_COOP_STAGED=$dest"
