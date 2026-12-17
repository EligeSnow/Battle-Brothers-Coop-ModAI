[CmdletBinding()]
param([switch]$ForSetup)
$ErrorActionPreference='Stop'
$marker=Join-Path $PSScriptRoot 'scoped-v9-wanderers.marker'
if(!$ForSetup){
    if(!(Test-Path -LiteralPath $marker)){return}
    if(!(Test-Path -LiteralPath $marker -PathType Leaf) -or
       (Get-Item -LiteralPath $marker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
       [IO.File]::ReadAllText($marker).Trim() -cne 'BB-COOP-SCOPED-V9-WANDERERS-1'){
        throw 'Invalid co-op v9 map observation marker.'
    }
}
'get_bbcoop_v9_wanderers_files_qa.ps1'
'update_campaign_live_wanderers_overlay_qa.ps1'
'src\scripts\coop_live_wanderers.nut'
'src\scripts\coop_wanderer_marker.nut'