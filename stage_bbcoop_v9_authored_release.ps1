[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$NativeDirectory)
# Unpacked authored v9 layer for review; not a game installer or approval.
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $f=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected v9 stage input.'}
    }
    $f
}
function Sha([string]$File){(Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToLowerInvariant()}
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$build=Checked $layout.Build
$n=Checked $NativeDirectory
if(!$n.PSIsContainer -or $n.Name -cne 'native' -or
   $n.Parent.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$' -or
   $n.Parent.Parent.FullName -cne $build.FullName){throw 'Expected a separate locally built release-native directory.'}
$data=Checked (Join-Path $n.FullName 'manifest.json')
if($data.PSIsContainer -or $data.Length -gt 16384){throw 'Unexpected native manifest.'}
$p=[IO.File]::ReadAllText($data.FullName) | ConvertFrom-Json
$native=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
          'bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')
if($p.format -ne 1 -or $p.configuration -cne 'Release' -or $p.architecture -cne 'x86' -or
   $p.live_application_lane -ne $true -or $p.debug_application_lane -ne $false -or
   $p.release_helpers -ne $true -or @($p.files).Count -ne $native.Count){
    throw 'The v9 authored layer requires the five Release helpers with testing disabled.'
}
$project=Checked $PSScriptRoot
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$entries=@(foreach($row in @($p.files)){
    if($row.file -cnotin $native -or !$seen.Add($row.file) -or $row.sha256 -cnotmatch '^[A-F0-9]{64}$'){
        throw 'Unexpected native helper path or digest.'
    }
    $f=Checked (Join-Path $n.FullName $row.file)
    if($f.PSIsContainer -or (Sha $f.FullName) -cne $row.sha256.ToLowerInvariant()){
        throw 'Native helper differs from the generated build manifest.'
    }
    @{File=$f.FullName;Path=('native/'+$row.file);Hash=$row.sha256.ToLowerInvariant()}
})
$files=@(& (Join-Path $project.FullName 'get_bbcoop_v9_live_files.ps1') -ForSetup)
if($files.Count -ne 58 -or @($files | Sort-Object -Unique).Count -ne 58 -or 'stage_bbcoop_world_role_hud.ps1' -cnotin $files){throw 'Unexpected authored layer file count.'}
$entries+=@(foreach($rel in $files){
    if(($rel -cnotmatch '^(?:src\\scripts\\)?[A-Za-z0-9_-]+[.](?:nut|ps1)$' -and
        $rel -cne 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut') -or
       $rel -match 'extract|fixture|probe|_qa[.]ps1$|_test[.]' -or
       !$seen.Add('mod/'+$rel)){throw 'Only authored publication files may enter the stage.'}
    $f=Checked (Join-Path $project.FullName $rel)
    if($f.PSIsContainer -or $f.Length -gt 524288){throw 'Unexpected source input size.'}
    @{File=$f.FullName;Path=('mod/'+$rel.Replace([char]92,[char]47));Hash=(Sha $f.FullName)}
})
$run=Join-Path $build.FullName ('v9-authored-layer-'+[guid]::NewGuid().ToString('N'))
$stage=Join-Path $run 'authored'
$null=New-Item -ItemType Directory -Path $run
$null=New-Item -ItemType Directory -Path $stage
$manifestRows=@(foreach($x in ($entries | Sort-Object {$_.Path})){
    $to=Join-Path $stage $x.Path
    $null=New-Item -ItemType Directory -Force -Path (Split-Path -Parent $to)
    [IO.File]::Copy($x.File,$to,$false)
    if((Sha $to) -cne $x.Hash){throw 'Author layer file changed during staging.'}
    [ordered]@{Path=$x.Path;Sha256=$x.Hash}
})
$index=Join-Path $run 'inventory.json'
[IO.File]::WriteAllText($index,([ordered]@{Schema='bbcoop-authored-layer-1';Files=$manifestRows} | ConvertTo-Json -Depth 4))
"BB_COOP_V9_AUTHORED_LAYER=$stage"
"BB_COOP_V9_AUTHORED_LAYER_INVENTORY_SHA256=$(Sha $index) FILES=$($manifestRows.Count)"
