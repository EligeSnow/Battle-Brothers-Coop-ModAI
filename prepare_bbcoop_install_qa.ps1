[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$OverlayDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe,
    [ValidateSet('ValidateOnly','Stage','InstallFresh')][string]$Action='ValidateOnly'
)
$ErrorActionPreference='Stop'
$b=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build
$base=Get-Item -LiteralPath $b
if($base.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected build folder.'}
function Inside([string]$Path) {
    $record=Get-Item -LiteralPath $Path
    if(!$record.FullName.StartsWith($b+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Only local generated build files are accepted.'}
    $q=$record
    while($q.FullName -cne $b){
        if($q.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected generated input.'}
        $q=if($q -is [IO.DirectoryInfo]){$q.Parent}else{$q.Directory}
        if(!$q){throw 'Expected ancestry under the game build folder.'}
    }
    $record
}
$n=Inside $NativeDirectory
$o=Inside $OverlayDirectory
$r=Inside $Recipe
if(!$n.PSIsContainer -or $n.Name -cne 'native' -or $n.Parent.Name -cnotmatch '^native-playtest-[a-f0-9]{32}$' -or
   $n.Parent.Parent.FullName -cne $b -or !$o.PSIsContainer -or $o.Parent.FullName -cne $b -or
   $o.Name -cnotmatch '^overlay-reproduced-[a-f0-9]{32}$' -or $r.PSIsContainer -or
   $r.DirectoryName -cne $b -or $r.Name -cnotmatch '^overlay-recipe-[a-f0-9]{32}\.json$'){
    throw 'Use the actual outputs of the local native and overlay preparation tools.'
}
$native=Get-Content -Raw -LiteralPath (Inside (Join-Path $n.FullName 'manifest.json')).FullName|ConvertFrom-Json
$overlay=Get-Content -Raw -LiteralPath $r.FullName|ConvertFrom-Json -AsHashtable
if($native.format -ne 1 -or $native.architecture -cne 'x86' -or $native.configuration -cne 'Release' -or $overlay.version -ne 1){
    throw 'Expected a reviewed Release x86 native bundle and format-1 recipe.'
}
$expectedNative=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
    'bb-coop-bootstrap-wire-qa.exe','bb-coop-peer-probe-qa.exe','bb-coop-pair-archive-qa.exe')
$property=$native.PSObject.Properties['release_helpers']
if($null -ne $property -and $property.Value -eq $true){
    if($native.live_application_lane -ne $true -or $native.debug_application_lane -ne $false){
        throw 'Live native files require Release application hooks with QA disabled.'
    }
    $expectedNative=@('bb-coop-bridge.dll','bb-coop-launcher.exe','bb-coop-desktop-check.exe',
        'bb-coop-campaign-transfer.exe','bb-coop-lan-route.exe')
}
$expectedOverlay=@('campaign-peer-watch-mod','campaign-variable-roster-mod','campaign-result-rejoin-mod','campaign-save-roundtrip-mod')
$entries=[Collections.Generic.List[object]]::new()
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach($row in @($native.files)){
    if($row.file -cnotin $expectedNative -or !$seen.Add($row.file) -or $row.sha256 -cnotmatch '^[A-F0-9]{64}$'){
        throw 'Unexpected native filename or digest.'
    }
    $path=Inside (Join-Path $n.FullName $row.file)
    if($path.PSIsContainer -or (Get-FileHash -LiteralPath $path.FullName).Hash -cne $row.sha256){throw 'Native asset hash mismatch.'}
    $entries.Add(@{Source=$path.FullName;Relative=$row.file;Hash=$row.sha256})
}
if($seen.Count -ne $expectedNative.Count -or $overlay.overlays.Count -ne $expectedOverlay.Count){throw 'Incomplete reviewed inputs.'}
foreach($name in $expectedOverlay){
    $plan=$overlay.overlays[$name]
    if(!$plan -or $plan.Count -lt 1 -or $plan.Count -gt 64){throw 'Unexpected runtime script inventory.'}
    foreach($path in $plan.Keys){
        if($path -cnotmatch '^scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut\z' -or $plan[$path].sha256 -cnotmatch '^[a-f0-9]{64}$'){
            throw 'Unexpected overlay filename or digest.'
        }
        $relative="$name/"+$path
        if(!$seen.Add($relative)){throw 'Duplicate overlay asset.'}
        $actual=Inside (Join-Path $o.FullName $relative)
        $sum=(Get-FileHash -LiteralPath $actual.FullName).Hash
        if($actual.PSIsContainer -or $sum.ToLowerInvariant() -cne $plan[$path].sha256){throw "Reproduced script digest mismatch: $relative"}
        $entries.Add(@{Source=$actual.FullName;Relative=$relative;Hash=$sum})
    }
}
$names=$expectedNative+$expectedOverlay
$collisions=@($names|Where-Object {Test-Path -LiteralPath (Join-Path $b $_)})
if($Action -eq 'ValidateOnly'){
    "BB_PLAYTEST_PREPARE=PASS $($entries.Count) verified files; active targets present=$($collisions.Count)"
    return
}
if($Action -eq 'InstallFresh' -and ($collisions.Count -or (Get-Process BattleBrothers -ErrorAction SilentlyContinue))){
    throw 'InstallFresh is for a clean build folder with no game open. Existing files were not replaced.'
}
$stage=Join-Path $b ('playtest-ready-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -Path $stage -ItemType Directory
foreach($row in $entries){
    $to=Join-Path $stage $row.Relative
    $null=New-Item -Path (Split-Path -Parent $to) -ItemType Directory -Force
    Copy-Item -LiteralPath $row.Source -Destination $to
    if((Get-FileHash -LiteralPath $to).Hash -cne $row.Hash){throw 'A staged file differs from its manifest.'}
}
if($Action -eq 'Stage'){
    "BB_PLAYTEST_READY_STAGE=$stage"
    return
}
foreach($name in $names){
    if(Test-Path -LiteralPath (Join-Path $b $name)){throw 'An active target appeared. No file was overwritten.'}
    $from=Inside (Join-Path $stage $name)
    if((Split-Path -Parent $from.FullName) -cne $stage){throw 'Unexpected prepared child path.'}
    Move-Item -LiteralPath $from.FullName -Destination (Join-Path $b $name)
}
'BB_PLAYTEST_INSTALL_FRESH=PASS generated game-mod assets only; no replacement'
