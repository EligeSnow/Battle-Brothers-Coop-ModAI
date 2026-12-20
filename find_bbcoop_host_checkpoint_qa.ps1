[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{64}$')][string]$Build,
      [switch]$Available)
$ErrorActionPreference='Stop'
$root=(Join-Path (& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build 'role-qa')
$get=Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1'
$seen=@{}
foreach($d in (Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)){
    if($d.Name -cnotmatch '^\d{8}-\d{6}-A-[0-9a-f]{8}$' -or
       ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
    $path=Join-Path $d.FullName 'manifest.json'
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){continue}
    $m=Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
    if(!$m.private -or $m.sessionBuild -cne $Build -or $m.sessionTag -cnotmatch '^[A-F0-9]{32}$' -or $seen.ContainsKey($m.sessionTag)){continue}
    $seen[$m.sessionTag]=$true
    try {
        $picked=& $get -Role A -SessionTag $m.sessionTag -SessionBuild $Build
        if($picked){if($Available){return $true};return $picked}
    } catch {continue}
}
if($Available){return $false}
throw 'Нет завершённого сохранения этой сборки. Сначала сыграйте и сохраните кооперативную сессию.'
