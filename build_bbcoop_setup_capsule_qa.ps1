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
    [switch]$ScopedV9LiveCandidate,
    [switch]$ScopedV9PlayerPreview
)
$ErrorActionPreference='Stop'
if($ScopedV9PlayerPreview){$ScopedV9LiveCandidate=$true}
if($ScopedV9LiveCandidate){$ScopedV9WanderersPilot=$true}
if($ScopedV9WanderersPilot -or $ScopedV9DeparturePilot){$ScopedMixedPreview=$true}
if($ScopedMixedPreview){$ScopedResumePreview=$true}
if($ScopedResumePreview){$ScopedPreview=$true}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$root=$layout.Build
$rn=Get-Item -LiteralPath $Recipe
$nd=Get-Item -LiteralPath $NativeDirectory
if($rn.DirectoryName -cne $root -or $rn.Name -cnotmatch '^overlay-recipe-[a-f0-9]{32}\.json$' -or
   $nd.Parent.Parent.FullName -cne $root -or $nd.Name -cne 'native' -or
   $nd.Parent.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$'){
    throw 'Only the reviewed local generated inputs can be packed.'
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
            [IO.File]::WriteAllText($playerMarker,'BB-COOP-SCOPED-V9-PLAYER-PREVIEW-1',[Text.Encoding]::ASCII)
            Add-PayloadFile $playerMarker ($project+'scoped-v9-player-preview.marker')
        }
        $v9=@(& (Join-Path $PSScriptRoot 'get_bbcoop_v9_live_files.ps1') -ForSetup)
        if($v9.Count -ne 57 -or @($v9 | Sort-Object -Unique).Count -ne 57){throw 'Unexpected authored layer inventory.'}
        $scripts+=$v9
    }
    $scripts=@($scripts | Sort-Object -Unique)
    foreach($rel in $scripts){
        if($rel -cnotmatch '^(?:src\\(?:scripts|ui|session)\\)?[A-Za-z0-9_-]+\.(?:ps1|nut|cs|js|md)$' -and
           (!$ScopedV9LiveCandidate -or $rel -cne 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut')){
            throw 'Unexpected setup source path.'
        }
        Add-PayloadFile (Join-Path $PSScriptRoot $rel) ($project+$rel)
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
$setup=Join-Path $stage $(if($ScopedV9PlayerPreview){'Battle Brothers Co-op v9 Preview Setup.exe'}
    elseif($ScopedV9LiveCandidate){'Battle Brothers Co-op v9 QA Candidate.exe'}else{'Battle Brothers Co-op Setup.exe'})
$csc=Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /target:winexe /platform:anycpu /reference:System.IO.Compression.dll /reference:System.Windows.Forms.dll `
    "/resource:$zipPath,BattleBrothersCoop.SetupPayload" "/out:$setup" (Join-Path $PSScriptRoot 'src\tools\bbcoop_setup_bootstrap_qa.cs')
if($LASTEXITCODE -ne 0){throw 'Portable Setup build failed.'}
"BB_SETUP_CAPSULE=$setup"
"BB_SETUP_CAPSULE_INVENTORY=$($seen.Count) files"
