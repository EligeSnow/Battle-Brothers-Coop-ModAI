[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$OverlayRoot,[Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference='Stop'
$b='C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build'
$dest=[IO.Path]::GetFullPath($Destination)
if($dest -cnotmatch ('^'+[regex]::Escape($b)+'\\(?:qa-runs\\\d{8}-\d{6}-\d{4}\\[AB]|role-qa\\\d{8}-\d{6}-[AB]-[0-9a-f]{8})\\mod\z')){
    throw 'Runtime scripts must be staged inside a new isolated role.'
}
if(Test-Path -LiteralPath $dest){throw 'Isolated mod folder already exists.'}
$parent=Get-Item -LiteralPath (Split-Path -Parent $dest)
while($parent.FullName -cne $b){
    if(($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $null -eq $parent.Parent){
        throw 'Redirected isolated output directory.'
    }
    $parent=$parent.Parent
}
$files=@(& (Join-Path $PSScriptRoot 'get_bbcoop_runtime_scripts_qa.ps1') $OverlayRoot)
foreach($entry in $files){
    $target=Join-Path $dest ($entry.path.Replace('/','\'))
    $null=New-Item -Path (Split-Path -Parent $target) -ItemType Directory -Force
    Copy-Item -LiteralPath $entry.source -Destination $target
    if((Get-FileHash -LiteralPath $entry.source).Hash -cne (Get-FileHash -LiteralPath $target).Hash){
        throw 'An isolated script differs from the reviewed build.'
    }
}
