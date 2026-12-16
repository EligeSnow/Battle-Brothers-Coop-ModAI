[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe,
    [Parameter(Mandatory=$true)][string]$ToolDirectory
)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$stock=Join-Path $layout.Build ('setup-local-stock-'+[Guid]::NewGuid().ToString('N'))
$python=(Get-Command python -CommandType Application | Select-Object -First 1).Source
& (Join-Path $PSScriptRoot 'extract_bbcoop_local_stock_qa.ps1') -GameArchive (Join-Path $GameDirectory 'data\data_001.dat') -Recipe $Recipe -ToolDirectory $ToolDirectory -OutputDirectory $stock
$rebuild=@(& $python (Join-Path $PSScriptRoot 'src\tools\prepare_overlay_recipe_qa.py') apply --vanilla $stock --recipe $Recipe)
if($LASTEXITCODE -ne 0){throw 'Could not rebuild local game overlays.'}
$line=@($rebuild | Where-Object {$_ -like 'BB_REPRODUCED_OVERLAYS=*'})
if($line.Count -ne 1){throw 'Local overlay build did not return one verified folder.'}
& (Join-Path $PSScriptRoot 'assemble_bbcoop_owned_install_qa.ps1') -GameDirectory $GameDirectory -OutputDirectory $OutputDirectory -NativeDirectory $NativeDirectory -OverlayDirectory $line[0].Substring('BB_REPRODUCED_OVERLAYS='.Length) -Recipe $Recipe
