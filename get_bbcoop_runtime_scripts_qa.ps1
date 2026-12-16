[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$OverlayRoot)

$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
$base=(Resolve-Path -LiteralPath $OverlayRoot).ProviderPath
if ((Split-Path -Parent $base) -cne $root -or
    (Split-Path -Leaf $base) -cnotin @('campaign-peer-watch-mod','campaign-variable-roster-mod','campaign-result-rejoin-mod','campaign-save-roundtrip-mod')) {
    throw 'Only the reviewed standalone-role overlays are valid.'
}
$scriptRoot=Join-Path $base 'scripts'
foreach ($dir in @($base,$scriptRoot)) {
    $record=Get-Item -LiteralPath $dir -Force
    if (!$record.PSIsContainer -or ($record.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Runtime script roots may not be redirected.'
    }
}
$prefix=$scriptRoot+'\'
$seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($f in Get-ChildItem -LiteralPath $scriptRoot -Recurse -Force) {
    if (($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        !$f.FullName.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'The runtime overlay may not include a link or an outside path.'
    }
    if ($f.PSIsContainer -or $f.Extension -cne '.nut') {continue}
    $name='scripts/'+$f.FullName.Substring($prefix.Length).Replace('\','/')
    if ($name -cnotmatch '^scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut$' -or !$seen.Add($name)) {
        throw 'Invalid or duplicate runtime script path.'
    }
    [pscustomobject]@{path=$name;source=$f.FullName}
}
if ($seen.Count -eq 0) {throw 'No runtime scripts in the reviewed overlay.'}
