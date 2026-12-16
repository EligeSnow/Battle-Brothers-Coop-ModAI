[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{32}$')][string]$SessionTag,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{64}$')][string]$SessionBuild,
    [switch]$AllowLoopbackFixture
)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
$roles=Join-Path $root 'local\coop-campaign-1.5.0.15-build\role-qa'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$found=@()
foreach($dir in Get-ChildItem -LiteralPath $roles -Directory){
    if($dir.Name -cnotmatch "^\d{8}-\d{6}-$Role-[0-9a-f]{8}$" -or
       ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
    $mPath=Join-Path $dir.FullName 'manifest.json'
    if(!(Test-Path -LiteralPath $mPath -PathType Leaf)){continue}
    $mItem=Get-Item -LiteralPath $mPath
    if($mItem.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
    $m=Get-Content -Raw -LiteralPath $mPath | ConvertFrom-Json
    if($m.run -cne $dir.FullName -or $m.role -cne $Role -or $m.testExe -cne $exe -or
       $m.sessionTag -cne $SessionTag -or $m.sessionBuild -cne $SessionBuild -or
       $m.worldHash -cnotmatch '^[A-F0-9]{64}$' -or !$m.journeyAgreementDemo -or
       (!$m.private -and !$AllowLoopbackFixture)){continue}
    if(!$m.private -and ($m.local -notmatch '^127\.' -or $m.peer -notmatch '^127\.')){continue}
    $q=Get-Process -Id $m.pid -ErrorAction SilentlyContinue
    if($q -and $q.Path -ceq $exe -and
       [Math]::Abs(($mItem.CreationTime-$q.StartTime).TotalSeconds) -le 15){
        throw 'Close this exact session before examining its saved checkpoint.'
    }
    $profile=Join-Path $dir.FullName 'profile\Documents\Battle Brothers'
    $log=Join-Path $profile 'log.html'
    $save=Join-Path $profile "savegames\bbcoop_qa_campaign_journey_$Role.sav"
    if(!(Test-Path -LiteralPath $log -PathType Leaf) -or !(Test-Path -LiteralPath $save -PathType Leaf)){continue}
    foreach($part in @($log,$save)){
        $row=Get-Item -LiteralPath $part
        if($row.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected checkpoint files are refused.'}
    }
    $text=Get-Content -Raw -LiteralPath $log
    $frontier=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_FRONTIER role=party_$Role (F1;seed=\d+;seq=([1-9]\d*);tick=\d+;roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3})(?=<)")
    $agree=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_PASS role=party_$Role seq=([1-9]\d*)(?=<)")
    $write=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_SAVED role=party_$Role stem=bbcoop_qa_campaign_journey_$Role local=(-?\d+,-?\d+)(?=<)")
    if($frontier.Count -ne 1 -or $agree.Count -ne 1 -or $write.Count -ne 1 -or
       $frontier[0].Index -ge $agree[0].Index -or $agree[0].Index -ge $write[0].Index -or
       $frontier[0].Groups[2].Value -cne $agree[0].Groups[1].Value -or
       $text -match 'COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_REJECT|COOP_QA_BOOTSTRAP_FAILED|Script Error'){continue}
    $found+=[pscustomobject]@{
        Role=$Role;SessionTag=$SessionTag;SessionBuild=$SessionBuild;WorldHash=$m.worldHash
        Run=$dir.FullName;Save=$save;Sha256=(Get-FileHash -LiteralPath $save).Hash
        Snapshot=$frontier[0].Groups[1].Value;LocalTile=$write[0].Groups[1].Value;Generation=2
    }
}
if($found.Count -ne 1){throw 'There is no unique finished checkpoint for this role, session and build.'}
$found[0]
