[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Recipe,
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$StockDirectory,
    [Parameter(Mandatory=$true)][string]$RuntimeDirectory,
    [switch]$ScopedPreview,
    [switch]$ScopedResumePreview,
    [switch]$ScopedMixedPreview,
    [switch]$ScopedV9WanderersPilot,
    [switch]$ScopedV9DeparturePilot,
    [switch]$ScopedV9BagPreview,
    [switch]$ScopedV9StockAbilityPreview,
    [switch]$ScopedV9CalendarPreview,
    [switch]$ScopedV9SharedSpeedPreview,
    [switch]$ScopedV9DirectGearPreview,
    [string]$ReviewedBattleBaselineDirectory,
    [switch]$ScopedV9NetAiPreview,
    [switch]$ScopedV9DirectAiPreview,
    [switch]$ScopedV9LiveCandidate,
    [switch]$ScopedV9HostJournalCandidate,
    [switch]$ScopedV9CombatSyncPreview,
    [switch]$ScopedV9PlayerPreview
)
$ErrorActionPreference='Stop'
if($ScopedV9HostJournalCandidate){
    if($ScopedV9PlayerPreview -or $ScopedV9DeparturePilot -or $ScopedV9BagPreview -or
       $ScopedV9NetAiPreview -or $ScopedV9DirectAiPreview -or $ScopedV9CalendarPreview){
        throw 'Test the host action journal as a separate clean local installation.'
    }
    $ScopedV9LiveCandidate=$true
}
if($ScopedV9CombatSyncPreview -and (!$ScopedV9PlayerPreview -or $ScopedV9HostJournalCandidate -or $ScopedV9DeparturePilot)){
    throw 'The combat sync preview needs the player preview lane without QA pilots.'
}
$includeHostJournal=$ScopedV9HostJournalCandidate -or $ScopedV9CombatSyncPreview
if($ScopedV9PlayerPreview){$ScopedV9LiveCandidate=$true}
if($ScopedV9LiveCandidate){$ScopedV9WanderersPilot=$true}
if($ScopedV9CalendarPreview -and (!$ScopedV9LiveCandidate -or $ScopedV9PlayerPreview)){
    throw 'Calendar preview is an isolated QA Setup only.'
}
if($ScopedV9DirectGearPreview -and (!$ScopedV9SharedSpeedPreview -or !$ScopedV9StockAbilityPreview -or !$ScopedV9DirectAiPreview -or $ScopedV9PlayerPreview)){
    throw 'Dagger and warhammer preview requires an isolated shared-speed stock-ability QA package.'
}
if($ScopedV9SharedSpeedPreview -and (!$ScopedV9CalendarPreview -or $ScopedV9PlayerPreview)){
    throw 'Shared speed pilot is an opt-in isolated calendar QA package only.'
}
if($ScopedV9StockAbilityPreview -and (!$ScopedV9BagPreview -or !$ScopedV9LiveCandidate -or $ScopedV9PlayerPreview)){
    throw 'Stock ability preview is an isolated QA Setup only and requires the bag candidate.'
}
if($ScopedV9DirectAiPreview -and (!$ScopedV9NetAiPreview -or $ScopedV9PlayerPreview)){
    throw 'Stock direct AI skill timing is an opt-in isolated QA feature'
}
if($ScopedV9NetAiPreview -and (!$ScopedV9StockAbilityPreview -or $ScopedV9PlayerPreview)){
    throw 'Net AI preview is an isolated QA Setup only and requires the opt-in stock ability preview.'
}
if($ScopedV9BagPreview -and (!$ScopedV9LiveCandidate -or $ScopedV9PlayerPreview)){
    throw 'Bag preview is a disposable installed QA build only.'
}
if($ScopedV9WanderersPilot -or $ScopedV9DeparturePilot){$ScopedMixedPreview=$true}
if($ScopedMixedPreview){$ScopedResumePreview=$true}
if($ScopedResumePreview){$ScopedPreview=$true}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$root=$layout.Build
$battleOverrides=@{}
if($ScopedV9SharedSpeedPreview){
    if(!$ReviewedBattleBaselineDirectory){throw 'Use the byte-pinned prior tactical modules for a speed-only candidate.'}
    $base=Get-Item -LiteralPath (Resolve-Path -LiteralPath $ReviewedBattleBaselineDirectory).ProviderPath
    $relRoot=Join-Path $root 'setup-verify'
    if(!$base.PSIsContainer -or $base.Name -cne 'scripts' -or $base.Parent.Name -cne 'src' -or
        $base.Parent.Parent.Name -cne 'coop-campaign-1.5.0.15' -or $base.Parent.Parent.Parent.Name -cne 'local' -or
        $base.Parent.Parent.Parent.Parent.Name -cnotmatch '^pkg-[a-f0-9]{15}$' -or
        $base.Parent.Parent.Parent.Parent.Parent.FullName -cne $relRoot){throw 'Unexpected scoped baseline extraction'}
    $pinned=@{
       'coop_scoped_action_channel.nut'='2754786C4F16A53E5C50F42651AE2EDC073BB8C2874EDA00A0544B341747480F'
       'coop_scoped_melee_order.nut'='1892F928B3B324B597A4CD346B99C2803A5D419D3000545246DA6BA1973A6F0A'
       'coop_scoped_player_controls.nut'='AC1BACF6E57F20A67C6AF3DDEE9C69BB762A4AD7ED3DD9BCBC882C5609868AD7'
    }
    foreach($name in $pinned.Keys){
        $pin=Get-Item -LiteralPath (Join-Path $base.FullName $name)
        for($n=$pin;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
            if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected pinned battle script'}
        }
        if($pin.PSIsContainer -or (Get-FileHash -LiteralPath $pin.FullName).Hash -cne $pinned[$name]){
            throw 'Pinned reviewed tactical source changed'
        }
        if(!$ScopedV9DirectGearPreview){$battleOverrides[('src\scripts\'+$name)]=$pin.FullName}
    }
    if($ScopedV9DirectGearPreview){
        $gearPins=@{
            'coop_scoped_action_channel.nut'='7A16DD109CD9BB719E4628A5F06D159A0237DE6E77C7D06BBE1DFD8F68124B2D'
            'coop_scoped_melee_order.nut'='C524F981407153B438A19C2E604A6C885A5B3A407F939C980972E1859892EF4A'
            'coop_scoped_player_controls.nut'='A500BAD1C9FE1571654CB083F79A5C4418EAA5C41FAB1B10278AC86E88D98399'
            'coop_scoped_direct_weapon_proof.nut'='EB8F5E6F69CD3AC6F82EC1C7AD70AAC5E5B7B484F9361908519A5BB598A376DA'
        }
        foreach($name in $gearPins.Keys){
            $file=Join-Path $PSScriptRoot ('src\scripts\'+$name)
            if((Get-FileHash -LiteralPath $file).Hash -cne $gearPins[$name]){throw 'Reviewed direct gear source changed.'}
        }
    }
}elseif($ReviewedBattleBaselineDirectory){throw 'Do not use the speed-only override in another package.'}
$rn=Get-Item -LiteralPath $Recipe
$nd=Get-Item -LiteralPath $NativeDirectory
if($rn.DirectoryName -cne $root -or $rn.Name -cnotmatch '^overlay-recipe-[a-f0-9]{32}\.json$' -or
   $nd.Parent.Parent.FullName -cne $root -or $nd.Name -cne 'native' -or
   $nd.Parent.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$'){
    throw 'Only the reviewed local generated inputs can be packed.'
}
if($includeHostJournal){
    $owned=[IO.File]::ReadAllText($rn.FullName)|ConvertFrom-Json -AsHashtable
    $actor='scripts/entity/tactical/actor.nut'
    $before='a5b267e742a7be049e5f270e3fd9e21a7ead5f5071658842c40a29ebad3f6ddb'
    $after='804a7b8241ae2b321f8c952185c7a35d17746640d49e6aa8bb997bfa4ab344b5'
    foreach($layer in 'campaign-peer-watch-mod','campaign-variable-roster-mod','campaign-result-rejoin-mod'){
        $entry=$owned.overlays[$layer][$actor]
        if(!$entry -or $entry.base_sha256 -cne $before -or $entry.sha256 -cne $after -or
           ($entry.from -join '|') -cne ('game|'+$actor)){throw 'Host journal requires the reviewed owned-actor motion recipe'}
    }
    if($owned.overlays['campaign-save-roundtrip-mod'].Contains($actor)){throw 'Do not change the original test-world bootstrap actor'}
}
& python (Join-Path $PSScriptRoot 'src\tools\audit_bbcoop_patch_payload.py') --recipe $rn.FullName --stock $StockDirectory
if($LASTEXITCODE -ne 0){throw 'Patch audit flagged local stock content; nothing was packed.'}
$officialRuntime=Get-Item -LiteralPath $RuntimeDirectory
if(!$officialRuntime.PSIsContainer -or $officialRuntime.Name -cne 'runtime' -or
   $officialRuntime.Parent.Name -cnotmatch '^setup-powershell-[a-f0-9]{32}$' -or $officialRuntime.Parent.Parent.FullName -cne $root){
    throw 'Select the local extraction of the reviewed Microsoft release.'
}
$runtimeRoot=$officialRuntime.FullName
$officialZip=Join-Path $officialRuntime.Parent.FullName 'PowerShell-7.6.11-win-x64.zip'
if((Get-FileHash -LiteralPath $officialZip).Hash -cne '6BE9B24D7675E053209E4C7A388F01524D95C8EB083523B45EE40523D91A463A'){
    throw 'Microsoft runtime archive differs.'
}
$runtimeExe=Join-Path $runtimeRoot 'pwsh.exe'
$sig=Get-AuthenticodeSignature -LiteralPath $runtimeExe
if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation' -or
   !(Test-Path -LiteralPath (Join-Path $runtimeRoot 'LICENSE.txt') -PathType Leaf) -or
   !(Test-Path -LiteralPath (Join-Path $runtimeRoot 'ThirdPartyNotices.txt') -PathType Leaf)){
    throw 'A Microsoft-signed PowerShell runtime and notices are required on the packaging computer.'
}
$stage=Join-Path $root ('setup-capsule-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $stage
$zipPath=Join-Path $stage 'payload.zip'
$archive=[IO.Compression.ZipFile]::Open($zipPath,[IO.Compression.ZipArchiveMode]::Create)
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$published=[IO.Compression.ZipFile]::OpenRead($officialZip)
function Add-PayloadFile([string]$AbsolutePath,[string]$Inside) {
    $file=Get-Item -LiteralPath $AbsolutePath
    $relative=$Inside.Replace('\','/')
    if($relative -cnotmatch '^(?:[A-Za-z0-9_][A-Za-z0-9_. -]*/)*[A-Za-z0-9_][A-Za-z0-9_. -]*$' -or
       $file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       !$seen.Add($relative)){throw 'Unexpected file in package inventory.'}
    if ($relative -match '(?i)(?:^|/)(?:test_bbcoop_(?:weapon_bench_overlay|world_resource_(?:observation_overlay|runtime_pair)|candidate_pair|secondary_native_role_overlay|live_wanderers_observation_overlay|host_defense_actual_contact_overlay|host_defense_hook_overlay|host_solo_defense_overlay|crossbow_first_role|crossbow_hotbar_role_overlay)_qa[.]ps1|coop_(?:weapon_bench|world_resource_observation)_qa[.]nut)$') {
        throw 'Disposable battle and resource tests cannot ship in Setup.'
    }
    if($relative -match '(?i)(?:^|/)(?:test_bbcoop_(?:footwork_role|camera_wheel_role|world_click_role|shared_speed_role|neutral_solo_field|direct_weapon_role)_overlay_qa[.]ps1|coop_scoped_footwork_order(?:_test)?[.]nut)$'){
        throw 'Optional gameplay probes and incomplete Footwork are excluded from Setup.'
    }
    if ($relative -match '(?i)[.]nut$' -and
        [IO.File]::ReadAllText($file.FullName) -match 'BB_COOP_WEAPON_BENCH_SETUP|BB_COOP_QA_SOUND_MUTED|COOP_RESOURCE_QA_STOCK_DIALOG|BB_COOP_SECONDARY_NATIVE_PASS') {
        throw 'The normal campaign overlay cannot contain a disposable test hook.'
    }
    if($relative -like 'runtime/*'){
        $verified=$published.GetEntry($relative.Substring('runtime/'.Length))
        if(!$verified -or $verified.Length -ne $file.Length){throw 'PowerShell file absent from the pinned release.'}
        $stream=$verified.Open()
        try{$known=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream))}finally{$stream.Dispose()}
        if((Get-FileHash -LiteralPath $file.FullName).Hash -cne $known){throw 'PowerShell asset differs from the Microsoft release.'}
    }
    if($relative -notlike 'runtime/*'){
        $parent=$file.Directory
        while($parent){
            if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected package input.'}
            $parent=$parent.Parent
        }
    }
    $entry=$archive.CreateEntry($relative,[IO.Compression.CompressionLevel]::Optimal)
    $source=[IO.File]::OpenRead($file.FullName)
    $stream=$entry.Open()
    try{$source.CopyTo($stream)}finally{$source.Dispose();$stream.Dispose()}
}
try{
    $runtime=Get-Item -LiteralPath $runtimeRoot
    if($runtime.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected PowerShell runtime.'}
    foreach($f in (Get-ChildItem -LiteralPath $runtimeRoot -File)){
        if($f.Name -cmatch '^[-A-Za-z0-9_.]+\.dll$' -or $f.Name -cin @('pwsh.exe','pwsh.deps.json','pwsh.runtimeconfig.json','powershell.config.json','LICENSE.txt','ThirdPartyNotices.txt')){
            Add-PayloadFile $f.FullName ('runtime/'+$f.Name)
        }
    }
    # Add-Type compiles the co-op rendezvous helper using these public reference assemblies.
    $referenceDir=Get-Item -LiteralPath (Join-Path $runtimeRoot 'ref')
    if(!$referenceDir.PSIsContainer -or ($referenceDir.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Missing or redirected reference assembly directory.'
    }
    $references=@(Get-ChildItem -LiteralPath $referenceDir.FullName -File -Filter '*.dll')
    if($references.Count -ne 167){throw 'Reference assembly inventory differs from the Microsoft release.'}
    foreach($reference in $references){
        Add-PayloadFile $reference.FullName ('runtime/ref/'+$reference.Name)
    }
    foreach($module in @('Microsoft.PowerShell.Management','Microsoft.PowerShell.Security','Microsoft.PowerShell.Utility')){
        $folder=Join-Path $runtimeRoot ('Modules/'+$module)
        if((Get-Item -LiteralPath $folder).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected runtime module.'}
        foreach($f in (Get-ChildItem -LiteralPath $folder -File -Recurse)){
            if($f.Extension -in @('.dll','.cdxml','.psd1','.psm1','.ps1xml','.txt')){
                Add-PayloadFile $f.FullName ('runtime/'+[IO.Path]::GetRelativePath($runtimeRoot,$f.FullName))
            }
        }
    }
    $project='local/coop-campaign-1.5.0.15/'
    $build='local/coop-campaign-1.5.0.15-build/'
    $assemble=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'assemble_bbcoop_owned_install_qa.ps1')
    $items=[regex]::Match($assemble,'(?s)\$runtime=@\((.*?)\n\)').Groups[1].Value
    $scripts=@([regex]::Matches($items,"'([^']+)'") | ForEach-Object {$_.Groups[1].Value})
    if($scripts.Count -lt 30 -or $scripts.Count -gt 50){throw 'Unexpected approved project script inventory.'}
    $scripts+=@('stage_bbcoop_owned_game_qa.ps1','run_bbcoop_setup_qa.ps1',
                'show_bbcoop_setup_qa.ps1','extract_bbcoop_local_stock_qa.ps1',
                'apply_bbcoop_overlay_recipe_qa.ps1','get_bbcoop_setup_tools_qa.ps1',
                'assemble_bbcoop_owned_install_qa.ps1','prepare_bbcoop_install_qa.ps1','SETUP.md')
    $recipePlan=Get-Content -Raw -LiteralPath $rn.FullName|ConvertFrom-Json -AsHashtable
    $netSources=@{
        'scripts/ai/tactical/agent.nut'='47944039ad3b2b756fa1435c30b0d1fdd67510b1d8755988153a48ba3fd0aa0d';
        'scripts/skills/actives/break_free_skill.nut'='3a2c3f6218772b641a093e6afcfdca4b29daff31ea2345442f0113b768efe6dc'
    }
    foreach($layer in $recipePlan.overlays.Keys){
        $direct='scripts/skills/skill.nut'
        $directRef=$recipePlan.overlays[$layer][$direct]
        $allowDirect=$ScopedV9DirectAiPreview -and $layer -cin @('campaign-variable-roster-mod','campaign-result-rejoin-mod')
        if($allowDirect){
            if($null -eq $directRef -or $directRef.from[0] -cne 'game' -or $directRef.from[1] -cne $direct -or
               $directRef.sha256 -cne 'b77157e8104724a17390062c9363990d5393fae601023e608c2fa0f1c9c73914'){
                throw 'Wrong exact direct AI recipe for the tested layer'
            }
        }elseif($null -ne $directRef){throw 'Unrequested direct AI stock script in the package recipe'}
        foreach($stockScript in $netSources.Keys){
            $ref=$recipePlan.overlays[$layer][$stockScript]
            $allowed=$ScopedV9NetAiPreview -and $layer -cin @('campaign-variable-roster-mod','campaign-result-rejoin-mod')
            if($allowed){
                if($null -eq $ref -or $ref.from[0] -cne 'game' -or $ref.from[1] -cne $stockScript -or
                   $ref.sha256 -cne $netSources[$stockScript]){throw 'Wrong exact Net AI recipe for the opted-in layer'}
            } elseif($null -ne $ref){throw 'A Net AI stock edit appeared outside the opted-in recipe'}
        }
    }
    foreach($overlay in $recipePlan.overlays.Values){
        foreach($row in $overlay.Values){
            if($row.from[0] -cne 'project'){continue}
            $patchSource=$row.from[1]
            if($patchSource -cnotmatch '^src/scripts/[A-Za-z0-9_-]+\.nut$' -or
               (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $patchSource)).Hash.ToLowerInvariant() -cne $row.base_sha256){
                throw 'An authored patch input differs from its manifest.'
            }
            $scripts+=$patchSource.Replace('/','\')
        }
    }
    if($ScopedPreview){
        $scopeMarker=Join-Path $stage 'scoped-preview-v4.marker'
        [IO.File]::WriteAllText($scopeMarker,'BB-COOP-SCOPED-PREVIEW-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $scopeMarker ($project+'scoped-preview-v4.marker')
        $scripts+=@(& (Join-Path $PSScriptRoot 'get_bbcoop_scoped_preview_files_qa.ps1'))
    }
    if($includeHostJournal){
        $mark=Join-Path $stage 'scoped-v9-host-journal.marker'
        [IO.File]::WriteAllText($mark,'BB-COOP-HOST-JOURNAL-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $mark ($project+'scoped-v9-host-journal.marker')
        $scripts+=@('src\scripts\coop_scoped_ai_authority.nut','src\scripts\coop_scoped_ai_authority_channel.nut',
            'src\scripts\coop_scoped_ai_dagger_replay.nut','src\scripts\coop_scoped_ai_dagger_pilot.nut',
            'src\scripts\coop_scoped_ai_move.nut','src\scripts\coop_scoped_ai_route.nut',
            'src\scripts\coop_native_spearwall_entry_lease.nut')
    }
    if($ScopedResumePreview){
        $resumeMarker=Join-Path $stage 'scoped-preview-resume.marker'
        [IO.File]::WriteAllText($resumeMarker,'BB-COOP-SCOPED-RESUME-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $resumeMarker ($project+'scoped-preview-resume.marker')
        $scripts+=@('update_campaign_scoped_resume_overlay_qa.ps1','update_campaign_scoped_resume_cold_qa.ps1')
    }
    if($ScopedMixedPreview){
        $mixedMarker=Join-Path $stage 'scoped-preview-mixed.marker'
        [IO.File]::WriteAllText($mixedMarker,'BB-COOP-SCOPED-MIXED-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $mixedMarker ($project+'scoped-preview-mixed.marker')
    }
    if($ScopedV9DeparturePilot){
        $depart=Join-Path $stage 'scoped-v9-departure.marker'
        [IO.File]::WriteAllText($depart,'BB-COOP-SCOPED-V9-DEPARTURE-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $depart ($project+'scoped-v9-departure.marker')
    }
    if($ScopedV9BagPreview){
        $bag=Join-Path $stage 'scoped-v9-bag-preview.marker'
        [IO.File]::WriteAllText($bag,'BB-COOP-SCOPED-V9-BAG-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $bag ($project+'scoped-v9-bag-preview.marker')
        $scripts+=@('stage_bbcoop_scoped_bag_preview.ps1','src\scripts\coop_inventory_bag_address.nut',
            'src\scripts\coop_tactical_stock_perks.nut','src\scripts\coop_scoped_bandage_order.nut',
            'src\scripts\coop_bandage_evidence.nut')
    }
    if($ScopedV9StockAbilityPreview){
        $mark=Join-Path $stage 'scoped-v9-stock-ability-preview.marker'
        [IO.File]::WriteAllText($mark,'BB-COOP-STOCK-ABILITY-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $mark ($project+'scoped-v9-stock-ability-preview.marker')
        $scripts+=@('stage_bbcoop_stock_ability_preview.ps1','src\scripts\coop_scoped_throw_net_order.nut')
    }
    if($ScopedV9DirectGearPreview){
        $gearMarker=Join-Path $stage 'scoped-v9-direct-gear-preview.marker'
        [IO.File]::WriteAllText($gearMarker,'BB-COOP-DIRECT-GEAR-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $gearMarker ($project+'scoped-v9-direct-gear-preview.marker')
        $scripts+='src\scripts\coop_scoped_direct_weapon_proof.nut'
    }
    if($ScopedV9NetAiPreview){
        $netMarker=Join-Path $stage 'scoped-v9-net-ai-preview.marker'
        [IO.File]::WriteAllText($netMarker,'BB-COOP-SCOPED-V9-NET-AI-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $netMarker ($project+'scoped-v9-net-ai-preview.marker')
        $scripts+='stage_bbcoop_stock_net_rng_preview.ps1'
    }
    if($ScopedV9DirectAiPreview){
        $directMarker=Join-Path $stage 'scoped-v9-direct-ai-preview.marker'
        [IO.File]::WriteAllText($directMarker,'BB-COOP-SCOPED-V9-DIRECT-AI-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $directMarker ($project+'scoped-v9-direct-ai-preview.marker')
        $scripts+='src\scripts\coop_scoped_ai_rhythm.nut'
    }
    if($ScopedV9SharedSpeedPreview){
        $speedMarker=Join-Path $stage 'scoped-v9-shared-speed.marker'
        [IO.File]::WriteAllText($speedMarker,'BB-COOP-SHARED-SPEED-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $speedMarker ($project+'scoped-v9-shared-speed.marker')
        $scripts+=@('stage_bbcoop_shared_speed_role_qa.ps1')
    }
    if($ScopedV9CalendarPreview){
        $mark=Join-Path $stage 'scoped-v9-calendar-preview.marker'
        [IO.File]::WriteAllText($mark,'BB-COOP-CALENDAR-QA-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $mark ($project+'scoped-v9-calendar-preview.marker')
        $scripts+=@('stage_bbcoop_calendar_preview.ps1','src\scripts\coop_world_calendar_channel.nut',
            'src\scripts\coop_world_calendar_sample.nut','src\scripts\coop_world_calendar_reconciler.nut')
    }
    if($ScopedV9WanderersPilot){
        $wanderers=Join-Path $stage 'scoped-v9-wanderers.marker'
        [IO.File]::WriteAllText($wanderers,'BB-COOP-SCOPED-V9-WANDERERS-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $wanderers ($project+'scoped-v9-wanderers.marker')
        $scripts+=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_wanderers_files_qa.ps1') -ForSetup)
    }
    if($ScopedV9LiveCandidate){
        $liveMarker=Join-Path $stage 'scoped-v9-live.marker'
        [IO.File]::WriteAllText($liveMarker,'BB-COOP-SCOPED-V9-LIVE-MENUS-1',[Text.Encoding]::ASCII)
        Add-PayloadFile $liveMarker ($project+'scoped-v9-live.marker')
        if($ScopedV9PlayerPreview){
            $playerMarker=Join-Path $stage 'scoped-v9-player-preview.marker'
            $variant=if($ScopedV9CombatSyncPreview){'BB-COOP-V9.1-COMBAT-SYNC-PREVIEW-1'}else{'BB-COOP-SCOPED-V9-PLAYER-PREVIEW-1'}
            [IO.File]::WriteAllText($playerMarker,$variant,[Text.Encoding]::ASCII)
            Add-PayloadFile $playerMarker ($project+'scoped-v9-player-preview.marker')
        }
        $v9=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_live_files.ps1') -ForSetup)
        if($v9.Count -ne 58 -or @($v9 | Sort-Object -Unique).Count -ne 58 -or 'stage_bbcoop_world_role_hud.ps1' -cnotin $v9){throw 'Unexpected authored layer inventory.'}
        $scripts+=$v9
    }
    $scripts=@($scripts | Sort-Object -Unique)
    foreach($rel in $scripts){
        if($rel -cnotmatch '^(?:src\\(?:scripts|ui|session)\\)?[A-Za-z0-9_-]+\.(?:ps1|nut|cs|js|md)$' -and
           (!$ScopedV9LiveCandidate -or $rel -cne 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut')){
            throw 'Unexpected setup source path.'
        }
        $selected=if($battleOverrides.ContainsKey($rel)){$battleOverrides[$rel]}else{Join-Path $PSScriptRoot $rel}
        Add-PayloadFile $selected ($project+$rel)
    }
    $plan=Get-Content -Raw -LiteralPath (Join-Path $nd.FullName 'manifest.json')|ConvertFrom-Json
    $natives=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe','bb-coop-bootstrap-wire-qa.exe',
               'bb-coop-peer-probe-qa.exe','bb-coop-pair-archive-qa.exe')
    if($ScopedV9LiveCandidate){
        if($plan.release_helpers -ne $true -or $plan.debug_application_lane -ne $false -or
           $plan.live_application_lane -ne $true){throw 'Candidate requires the live Release tools without QA modes.'}
        $natives=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
                  'bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')
    }
    if($plan.files.Count -ne $natives.Count -or $plan.architecture -cne 'x86' -or $plan.configuration -cne 'Release'){
        throw 'Unexpected native package manifest.'
    }
    $nativePrefix=$build+$nd.Parent.Name+'/native/'
    foreach($entry in $plan.files){
        if($entry.file -cnotin $natives -or $entry.sha256 -cnotmatch '^[A-F0-9]{64}$'){
            throw 'Unexpected native asset entry.'
        }
        $file=Join-Path $nd.FullName $entry.file
        if((Get-FileHash -LiteralPath $file).Hash -cne $entry.sha256){throw 'Native asset hash mismatch.'}
        Add-PayloadFile $file ($nativePrefix+$entry.file)
    }
    Add-PayloadFile (Join-Path $nd.FullName 'manifest.json') ($nativePrefix+'manifest.json')
    Add-PayloadFile $rn.FullName ($build+$rn.Name)
} finally {$archive.Dispose();$published.Dispose()}
foreach($name in $seen){
    if($name -match '(?i)(?:^|/)(?:BattleBrothers\.exe|data_\d+\.dat|logs?|savegames)(?:/|$)|\.(?:sav|log|cnut|key)$'){
        throw 'The capsule must not include original game files, logs, saves, or secrets.'
    }
}
$setup=Join-Path $stage $(if($ScopedV9CombatSyncPreview){'Battle Brothers Co-op v9.1 Combat Sync Preview Setup.exe'}
    elseif($ScopedV9PlayerPreview){'Battle Brothers Co-op v9 Preview Setup.exe'}
    elseif($ScopedV9LiveCandidate){'Battle Brothers Co-op v9 QA Candidate.exe'}else{'Battle Brothers Co-op Setup.exe'})
$csc=Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /target:winexe /platform:anycpu /reference:System.IO.Compression.dll /reference:System.Windows.Forms.dll `
    "/resource:$zipPath,BattleBrothersCoop.SetupPayload" "/out:$setup" (Join-Path $PSScriptRoot 'src\tools\bbcoop_setup_bootstrap_qa.cs')
if($LASTEXITCODE -ne 0){throw 'Portable Setup build failed.'}
"BB_SETUP_CAPSULE=$setup"
"BB_SETUP_CAPSULE_INVENTORY=$($seen.Count) files"
