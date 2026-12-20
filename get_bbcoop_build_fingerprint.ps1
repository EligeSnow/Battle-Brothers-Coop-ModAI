[CmdletBinding()]
param([switch]$ReviewedScenario,[switch]$ManualDemo,[switch]$SharedPatrolDemo,[switch]$JourneyAgreementDemo,[switch]$CoopMenuDemo)

$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$data=Join-Path $root 'data\data_001.dat'
if ($CoopMenuDemo) { $JourneyAgreementDemo=$true }
if ($JourneyAgreementDemo) { $SharedPatrolDemo=$true }
if ($SharedPatrolDemo) { $ReviewedScenario=$true }
$mod=Join-Path $b $(if($ReviewedScenario){'campaign-variable-roster-mod'}else{'campaign-peer-watch-mod'})
$bridge=Join-Path $b 'bb-coop-bridge.dll'
$exePin='9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53'
$dataPin='1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'
$exeHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
$dataHash=(Get-FileHash -LiteralPath $data -Algorithm SHA256).Hash
if ($exeHash -cne $exePin -or $dataHash -cne $dataPin) {
    throw 'The test executable or original data archive does not match the reviewed GOG build.'
}
$rows=[System.Collections.Generic.List[string]]::new()
$rows.Add('game.exe:'+ $exeHash)
$rows.Add('game.data001:'+ $dataHash)
$rows.Add('co-op.bridge:'+ (Get-FileHash -LiteralPath $bridge -Algorithm SHA256).Hash)
if ($ManualDemo -and !$ReviewedScenario) {throw 'Manual demo needs the reviewed offer scenario.'}
if ($ReviewedScenario) {
    $rows.Add('scenario.control:' + $(if($ManualDemo){'manual'}else{'automatic'}))
    foreach ($name in @('update_campaign_encounter_cancel_overlay_qa.ps1',
                        'update_campaign_tactical_ownership_ui_qa.ps1',
                        'update_campaign_retreat_guard_qa.ps1',
                        'update_campaign_shared_pause_ui_qa.ps1',
                        'update_campaign_harbor_sync_qa.ps1',
                        'update_campaign_safe_startup_peer_overlay_qa.ps1',
                        'update_campaign_settlement_preflight_overlay_qa.ps1')) {
        $scriptPath=Join-Path $PSScriptRoot $name
        if ((Get-Item -LiteralPath $scriptPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The verified scenario updates may not refer outside the project.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash)
    }
}
if ($SharedPatrolDemo) {
    foreach ($name in @('update_campaign_shared_patrol_overlay_qa.ps1','src\scripts\coop_shared_patrol_qa.nut')) {
        $scriptPath=Join-Path $PSScriptRoot $name
        if ((Get-Item -LiteralPath $scriptPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The verified patrol modules may not refer outside the project.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash)
    }
}
if ($JourneyAgreementDemo) {
    foreach ($name in @('update_campaign_post_patrol_overlay_qa.ps1',
                        'update_campaign_journey_checkpoint_overlay_qa.ps1',
                        'update_campaign_journey_agreement_overlay_qa.ps1')) {
        $scriptPath=Join-Path $PSScriptRoot $name
        if ((Get-Item -LiteralPath $scriptPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The verified journey modules may not refer outside the project.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash)
    }
}
if ($CoopMenuDemo) {
    $update=Join-Path $PSScriptRoot 'update_bbcoop_main_menu_qa.ps1'
    $baseModule=Join-Path $root 'local\vanilla-1.5.0.15\scripts\ui\screens\menu\modules\main_menu_module.nut'
    foreach ($path in @($update,$baseModule)) {
        if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Menu source must not be redirected.'
        }
    }
    $baseModuleHash=(Get-FileHash -LiteralPath $baseModule -Algorithm SHA256).Hash
    if ($baseModuleHash -cne '191D11D0511D816C15D7AC8EC2B5A31D5D2C8E4CF7E5B47B0EDCB47550D413DB') {
        throw 'The extracted menu module does not match the reviewed build.'
    }
    $rows.Add('co-op.menu-transform:'+(Get-FileHash -LiteralPath $update -Algorithm SHA256).Hash)
    $rows.Add('game.menu-module-text:'+$baseModuleHash)
}
$scopeMarker=Join-Path $PSScriptRoot 'scoped-preview-v4.marker'
if($ReviewedScenario -and (Test-Path -LiteralPath $scopeMarker -PathType Leaf)){
    if((Get-Item -LiteralPath $scopeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($scopeMarker).Trim() -cne 'BB-COOP-SCOPED-PREVIEW-1'){
        throw 'The packaged co-op preview marker does not match.'
    }
    $rows.Add('scenario.scoped-preview:'+(Get-FileHash -LiteralPath $scopeMarker -Algorithm SHA256).Hash)
    foreach($name in (& (Join-Path $PSScriptRoot 'get_bbcoop_scoped_preview_files_qa.ps1'))){
        $file=Join-Path $PSScriptRoot $name
        if((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw 'A co-op preview input refers outside the reviewed package.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash)
    }
}
$wanderers=Join-Path $PSScriptRoot 'scoped-v9-wanderers.marker'
if($ReviewedScenario -and (Test-Path -LiteralPath $wanderers)){
    if(!(Test-Path -LiteralPath $scopeMarker -PathType Leaf)){
        throw 'Map observation requires a reviewed co-op preview.'
    }
    $inventory=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_wanderers_files_qa.ps1'))
    foreach($name in (@('scoped-v9-wanderers.marker','start_bbcoop_role_qa.ps1','start_bbcoop_resume_role_qa.ps1')+$inventory)){
        $file=Get-Item -LiteralPath (Join-Path $PSScriptRoot $name)
        if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){
            throw 'Unexpected v9 map observation input.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash)
    }
}
$mixedMarker=Join-Path $PSScriptRoot 'scoped-preview-mixed.marker'
if($ReviewedScenario -and (Test-Path -LiteralPath $mixedMarker -PathType Leaf)){
    if((Get-Item -LiteralPath $mixedMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($mixedMarker).Trim() -cne 'BB-COOP-SCOPED-MIXED-1'){
        throw 'The packaged co-op mixed-preview marker does not match.'
    }
    $rows.Add('scenario.scoped-mixed:'+(Get-FileHash -LiteralPath $mixedMarker -Algorithm SHA256).Hash)
}
$resumeMarker=Join-Path $PSScriptRoot 'scoped-preview-resume.marker'
if($ReviewedScenario -and (Test-Path -LiteralPath $scopeMarker -PathType Leaf) -and
    (Test-Path -LiteralPath $resumeMarker -PathType Leaf)){
    if((Get-Item -LiteralPath $resumeMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($resumeMarker).Trim() -cne 'BB-COOP-SCOPED-RESUME-1'){
        throw 'The packaged co-op resume marker does not match.'
    }
    foreach($name in @('scoped-preview-resume.marker','start_bbcoop_resume_role_qa.ps1',
        'update_campaign_scoped_resume_overlay_qa.ps1','update_campaign_scoped_resume_cold_qa.ps1')){
        $file=Join-Path $PSScriptRoot $name
        if((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw 'A co-op resume input refers outside the reviewed package.'
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash)
    }
}
$v9live=Join-Path $PSScriptRoot 'scoped-v9-live.marker'
if($ReviewedScenario -and (Test-Path -LiteralPath $v9live)){
    if(!(Test-Path -LiteralPath $scopeMarker -PathType Leaf) -or
       !(Test-Path -LiteralPath $mixedMarker -PathType Leaf) -or
       !(Test-Path -LiteralPath $resumeMarker -PathType Leaf) -or
       !(Test-Path -LiteralPath $v9live -PathType Leaf)){
        throw 'Live v9 menus require the complete verified co-op baseline.'
    }
    $list=Join-Path $PSScriptRoot 'get_bbcoop_v9_live_files.ps1'
    $ri=Get-Item -LiteralPath $list
    if($ri.PSIsContainer -or ($ri.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'The v9 live inventory must be local.'
    }
    $inventory=@(& $list)
    if($inventory.Count -ne 58 -or @($inventory | Sort-Object -Unique).Count -ne 58 -or 'stage_bbcoop_world_role_hud.ps1' -cnotin $inventory){throw 'Unexpected authored live-menu inventory count.'}
    foreach($native in @('bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')){
        $bin=Get-Item -LiteralPath (Join-Path $b $native)
        if($bin.PSIsContainer -or ($bin.Attributes -band [IO.FileAttributes]::ReparsePoint)){
            throw 'The verified live LAN helper must be installed locally.'
        }
        $rows.Add($native+':'+(Get-FileHash -LiteralPath $bin.FullName -Algorithm SHA256).Hash)
    }
    foreach($name in (@('scoped-v9-live.marker')+$inventory)){
        if($name -cnotmatch '^(?:src\\(?:scripts|ui)\\)?[A-Za-z0-9_-]+\.(?:ps1|nut|js|css|marker)$' -and
            $name -cne 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut'){
            throw 'Unexpected v9 live runtime path.'
        }
        $file=Get-Item -LiteralPath (Join-Path $PSScriptRoot $name)
        $base=(Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
        if($file.PSIsContainer -or !$file.FullName.StartsWith($base+'\',[StringComparison]::OrdinalIgnoreCase)){
            throw 'Unexpected staged live runtime file.'
        }
        for($part=$file;$part;$part=if($part -is [IO.FileInfo]){$part.Directory}else{$part.Parent}){
            if($part.Attributes -band [IO.FileAttributes]::ReparsePoint){
                throw 'A live v9 module points outside the verified package.'
            }
        }
        $rows.Add($name+':'+(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash)
    }
}
$manifestReader=Join-Path $PSScriptRoot 'get_bbcoop_runtime_scripts_qa.ps1'
$rows.Add('co-op.runtime-manifest:'+(Get-FileHash -LiteralPath $manifestReader -Algorithm SHA256).Hash)
foreach ($entry in (& $manifestReader $mod)) {
    $rows.Add($entry.path+':'+(Get-FileHash -LiteralPath $entry.source -Algorithm SHA256).Hash)
}
$rows.Sort([StringComparer]::Ordinal)
$combined=[Text.Encoding]::UTF8.GetBytes([string]::Join([char]10,$rows))
$bundle=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($combined))
"BB_COMPAT_FINGERPRINT=$bundle"
