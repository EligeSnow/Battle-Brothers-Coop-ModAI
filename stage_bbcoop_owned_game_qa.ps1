[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateSet('ValidateOnly','StageBase')][string]$Action='ValidateOnly'
)
$ErrorActionPreference='Stop'
function CheckedItem([string]$Path) {
    $record=Get-Item -LiteralPath $Path
    $node=$record
    while($node){
        if($node.Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw 'Linked or redirected folders are not supported.'
        }
        $node=if($node -is [IO.DirectoryInfo]){$node.Parent}else{$node.Directory}
    }
    $record
}
$source=CheckedItem $GameDirectory
if(!$source.PSIsContainer){throw 'Select the folder containing Battle Brothers.'}
if(![IO.Path]::IsPathFullyQualified($OutputDirectory)){throw 'Use an absolute local destination.'}
$dest=[IO.Path]::GetFullPath($OutputDirectory).TrimEnd('\')
$s=$source.FullName.TrimEnd('\')
if(!$dest -or $dest -notmatch '^[A-Za-z]:\\' -or
   $dest.Equals($s,[StringComparison]::OrdinalIgnoreCase) -or
   $dest.StartsWith($s+'\',[StringComparison]::OrdinalIgnoreCase) -or
   $s.StartsWith($dest+'\',[StringComparison]::OrdinalIgnoreCase) -or
   (Test-Path -LiteralPath $dest)){
    throw 'Choose a new, separate local folder. Existing folders are never overwritten.'
}
$parent=CheckedItem (Split-Path -Parent $dest)
if(!$parent.PSIsContainer){throw 'The destination parent must be an existing directory.'}
$exe=CheckedItem (Join-Path $s 'win32\BattleBrothers.exe')
$dat=CheckedItem (Join-Path $s 'data\data_001.dat')
if((Get-FileHash -LiteralPath $exe.FullName).Hash -cne '9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53' -or
   (Get-FileHash -LiteralPath $dat.FullName).Hash -cne '1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'){
    throw 'This playtest needs the reviewed Battle Brothers GOG 1.5.0.15 build.'
}
$paths=[Collections.Generic.List[object]]::new()
foreach($dir in @('data','win32','cursors')){
    $folder=CheckedItem (Join-Path $s $dir)
    $pattern=switch($dir){
        data {'^data_(?:00[1-9]|010)\.dat$'}
        win32 {'^(?:BattleBrothers\.exe|CoherentGTCore\.dll|CoherentGTJS\.dll|coherenticuin\.dll|coherenticuuc\.dll|CoherentUIGT\.dll|concrt140\.dll|Galaxy\.dll|icudt\.dll|icudtcoherent53\.dll|irrKlang\.dll|msvcp140\.dll|RenoirCore\.WindowsDesktop\.dll|ucrtbase\.dll|vcruntime140\.dll|WTF\.dll|xinput9_1_0\.dll|api-ms-win-(?:core|crt)-[a-z0-9-]+\.dll)$'}
        cursors {'^cursor_[a-z]+\.cur$'}
    }
    foreach($entry in (Get-ChildItem -LiteralPath $folder.FullName -File)){
        if($entry.Name -cnotmatch $pattern){continue}
        $file=CheckedItem $entry.FullName
        $paths.Add([pscustomobject]@{ File=$file; Relative=(Join-Path $dir $file.Name) })
    }
}
foreach($fontDir in @('data\gfx\fonts\cinzel','data\gfx\fonts\free_universal')){
    $folderPath=Join-Path $s $fontDir
    if(!(Test-Path -LiteralPath $folderPath -PathType Container)){continue}
    $folder=CheckedItem $folderPath
    foreach($entry in (Get-ChildItem -LiteralPath $folder.FullName -File)){
        if($entry.Name -cnotmatch '^(?:Cinzel-[A-Za-z]+\.ttf|FreeUniversal-[A-Za-z-]+\.ttf|OFL\.txt|SIL Open Font License\.txt)$'){continue}
        $file=CheckedItem $entry.FullName
        $paths.Add([pscustomobject]@{ File=$file; Relative=(Join-Path $fontDir $file.Name) })
    }
}

foreach($required in @('data\data_001.dat','win32\BattleBrothers.exe','win32\CoherentGTCore.dll','win32\CoherentUIGT.dll','win32\irrKlang.dll','cursors\cursor_hand.cur')){
    if($required -cnotin $paths.Relative){throw "Missing required game file: $required"}
}
[long]$bytes=($paths.File | Measure-Object Length -Sum).Sum
if($parent.PSDrive.Free -lt ($bytes + 128MB)){throw 'Not enough free space for the separate copy.'}
if($Action -eq 'ValidateOnly'){
    "BB_SETUP_BASE_PREFLIGHT=PASS $($paths.Count) game files, $bytes bytes"
    return
}
$staging=Join-Path $parent.FullName ('.bbcoop-setup-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $staging
foreach($dir in @('data','win32','cursors')){
    $null=New-Item -ItemType Directory -Path (Join-Path $staging $dir)
}
foreach($row in $paths){
    $target=Join-Path $staging $row.Relative
    $null=New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target)
    [IO.File]::Copy($row.File.FullName,$target,$false)
    if((Get-FileHash -LiteralPath $target).Hash -cne (Get-FileHash -LiteralPath $row.File.FullName).Hash){
        throw "The copied file did not verify: $($row.Relative)"
    }
}
# Atomic rename on the same volume; never merge into an existing installation.
[IO.Directory]::Move($staging,$dest)
"BB_SETUP_BASE_STAGED=PASS $($paths.Count) game files verified"
