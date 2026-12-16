[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$project=Get-Item -LiteralPath $PSScriptRoot
if($project.Name -cne 'coop-campaign-1.5.0.15' -or $project.Parent.Name -cne 'local'){
    throw 'The co-op scripts must be installed under the separate Battle Brothers test copy.'
}
$root=$project.Parent.Parent
for($d=$project;$null -ne $d;$d=$d.Parent){
    if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected co-op installation is not supported.'}
}
[pscustomobject]@{
    Root=$root.FullName
    Build=(Join-Path $project.Parent.FullName ($project.Name+'-build'))
}
