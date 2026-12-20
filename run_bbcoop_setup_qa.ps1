[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][string]$NativeDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe,
    [string]$ToolDirectory,
    [switch]$VerifyLiveCandidate
)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$liveCandidate=Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($liveCandidate){
    $game=Get-Item -LiteralPath (Resolve-Path -LiteralPath $GameDirectory).ProviderPath
    $dest=[IO.Path]::GetFullPath($OutputDirectory)
    if($VerifyLiveCandidate){
        if($game.Name -cne 'Battle Brothers - COOP TEST' -or (Split-Path -Parent $dest) -cne $game.Parent.FullName -or
           (Split-Path -Leaf $dest) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
           (Test-Path -LiteralPath $dest)){throw 'Self-test requires a new isolated role folder.'}
    }else{
        $previewPath=Join-Path $PSScriptRoot 'scoped-v9-player-preview.marker'
        if(!(Test-Path -LiteralPath $previewPath -PathType Leaf)){
            throw 'This v9 QA candidate only supports the isolated self-test.'
        }
        $preview=Get-Item -LiteralPath $previewPath
        if($preview.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid v9 player preview marker.'}
        $variant=[IO.File]::ReadAllText($preview.FullName).Trim()
        $installName=switch -CaseSensitive ($variant){
            'BB-COOP-SCOPED-V9-PLAYER-PREVIEW-1' {'Battle Brothers Co-op v9 Preview'}
            'BB-COOP-V9.1-COMBAT-SYNC-PREVIEW-1' {'Battle Brothers Co-op v9.1 Combat Sync Preview'}
            default {throw 'Unknown v9 player preview marker.'}
        }
        $expected=Join-Path $env:LOCALAPPDATA $installName
        if($dest -cne $expected -or (Test-Path -LiteralPath $dest)){
            throw 'The preview requires its own new local application folder.'
        }
    }
}elseif($VerifyLiveCandidate){throw 'Missing the live v9 candidate marker.'}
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
