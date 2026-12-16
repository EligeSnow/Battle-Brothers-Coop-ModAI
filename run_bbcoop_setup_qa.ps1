[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe,
    [string]$ToolDirectory
)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
if(!$ToolDirectory){
    $download=& (Join-Path $PSScriptRoot 'get_bbcoop_setup_tools_qa.ps1')
    if($download -cnotmatch '^BB_SETUP_TOOL_DIRECTORY=(.+)$'){throw 'Verified mod tools were not staged.'}
    $ToolDirectory=$Matches[1]
}
$stock=Join-Path $layout.Build ('setup-local-stock-'+[Guid]::NewGuid().ToString('N'))

& (Join-Path $PSScriptRoot 'extract_bbcoop_local_stock_qa.ps1') -GameArchive (Join-Path $GameDirectory 'data\data_001.dat') -Recipe $Recipe -ToolDirectory $ToolDirectory -OutputDirectory $stock
$rebuild=@(& (Join-Path $PSScriptRoot 'apply_bbcoop_overlay_recipe_qa.ps1') -StockDirectory $stock -Recipe $Recipe)
$line=@($rebuild | Where-Object {$_ -like 'BB_REPRODUCED_OVERLAYS=*'})
if($line.Count -ne 1){throw 'Local overlay build did not return one verified folder.'}
& (Join-Path $PSScriptRoot 'assemble_bbcoop_owned_install_qa.ps1') -GameDirectory $GameDirectory -OutputDirectory $OutputDirectory -NativeDirectory $NativeDirectory -OverlayDirectory $line[0].Substring('BB_REPRODUCED_OVERLAYS='.Length) -Recipe $Recipe
