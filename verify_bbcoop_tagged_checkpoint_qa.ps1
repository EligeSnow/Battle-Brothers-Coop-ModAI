[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$StagedPair)
$ErrorActionPreference='Stop'
$root=Join-Path ((& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Build) 'qa-runs'
$r=(Resolve-Path -LiteralPath $StagedPair).ProviderPath
if((Split-Path -Parent $r) -cne $root){throw 'Only a staged QA pair is accepted.'}
$m=Get-Content -Raw -LiteralPath (Join-Path $r 'manifest.json')|ConvertFrom-Json
if($m.run -cne $r -or !$m.reviewedStandalonePair -or !$m.sessionTag -or !$m.sessionBuild){
    throw 'No agreed lobby identity on the staged pair.'
}
$lookup=Join-Path $PSScriptRoot 'get_bbcoop_role_checkpoint_qa.ps1'
$a=& $lookup -Role A -SessionTag $m.sessionTag -SessionBuild $m.sessionBuild -AllowLoopbackFixture
$b=& $lookup -Role B -SessionTag $m.sessionTag -SessionBuild $m.sessionBuild -AllowLoopbackFixture
if ($a.SessionTag -cne $b.SessionTag -or $a.SessionBuild -cne $b.SessionBuild -or
    $a.WorldHash -cne $b.WorldHash -or $a.Snapshot -cne $b.Snapshot -or $a.Sha256 -ceq $b.Sha256 -or
    $a.LocalTile -cne '125,-4' -or $b.LocalTile -cne '121,-4') {throw 'The two tagged checkpoints do not describe the same cooperative save moment.'}
$badTag=[guid]::NewGuid().ToString('N').ToUpperInvariant()
$badBuild='0'*64
foreach($case in @(@($badTag,$m.sessionBuild),@($m.sessionTag,$badBuild))){
    $denied=$false
    try { $null=& $lookup -Role B -SessionTag $case[0] -SessionBuild $case[1] -AllowLoopbackFixture }
    catch {if($_.Exception.Message -like 'There is no unique finished checkpoint*'){$denied=$true}else{throw}}
    if(!$denied){throw 'The lookup accepted a different session identity or build.'}
}
'BB_TAGGED_CHECKPOINT_PAIR=PASS two separate saves at one point; wrong session and version rejected'
