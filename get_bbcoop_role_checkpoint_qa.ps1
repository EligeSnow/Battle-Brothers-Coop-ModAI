[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('A','B')][string]$Role,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{32}$')][string]$SessionTag,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9A-F]{64}$')][string]$SessionBuild,
    [switch]$AllowLoopbackFixture,
    [switch]$AllowTrophyShadowFixture,[switch]$AllowMarketShadowFixture
)
$ErrorActionPreference='Stop'
$root=(& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')).Root
if(($AllowTrophyShadowFixture -or $AllowMarketShadowFixture) -and (!$AllowLoopbackFixture -or
    (Split-Path -Leaf $root) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$')){
    throw 'Shadow checkpoints are isolated loopback QA only.'
}
$roles=Join-Path $root 'local\coop-campaign-1.5.0.15-build\role-qa'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$liveMarker=Join-Path $PSScriptRoot 'scoped-v9-live.marker'
$live=Test-Path -LiteralPath $liveMarker -PathType Leaf
if($live -and ($AllowTrophyShadowFixture -or $AllowMarketShadowFixture -or
   (Get-Item -LiteralPath $liveMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
   [IO.File]::ReadAllText($liveMarker).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1')){
    throw 'The verified live checkpoint path cannot read an isolated QA shadow.'
}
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
    $path=if($AllowTrophyShadowFixture){"savegames\bbcoop_qa_campaign_journey_${Role}_trophy_qa.sav"}
          elseif($AllowMarketShadowFixture){"savegames\bbcoop_qa_campaign_journey_"+$Role+"_market_qa.sav"}
          else{"savegames\bbcoop_qa_campaign_journey_$Role.sav"}
    $save=Join-Path $profile $path
    if(!(Test-Path -LiteralPath $log -PathType Leaf) -or (!$live -and !(Test-Path -LiteralPath $save -PathType Leaf))){continue}
    $inputs=if($live){@($log)}else{@($log,$save)}
    foreach($part in $inputs){
        $row=Get-Item -LiteralPath $part
        if($row.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected checkpoint files are refused.'}
    }
    $text=Get-Content -Raw -LiteralPath $log
    $frontier=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_FRONTIER role=party_$Role (F1;seed=\d+;seq=([1-9]\d*);tick=\d+;roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3})(?=<)")
    $agree=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_PASS role=party_$Role seq=([1-9]\d*)(?=<)")
    $suffix=if($live){'_v9_(?<sequence>[1-9][0-9]{0,19})'}
            elseif($AllowTrophyShadowFixture){'(?<shadow>_trophy_qa)?'}else{''}
    $write=[regex]::Matches($text,"COOP_QA_CAMPAIGN_JOURNEY_SAVED role=party_$Role stem=bbcoop_qa_campaign_journey_$Role$suffix local=(?<local>-?\d+,-?\d+)(?=<)")
    if($live){
        if($write.Count -lt 1 -or $frontier.Count -lt 1 -or
           $write[-1].Groups['sequence'].Value -cne $frontier[-1].Groups[2].Value){continue}
        $save=Join-Path $profile ("savegames\bbcoop_qa_campaign_journey_"+$Role+"_v9_"+$write[-1].Groups['sequence'].Value+".sav")
        if(!(Test-Path -LiteralPath $save -PathType Leaf)){continue}
        $saveItem=Get-Item -LiteralPath $save
        if($saveItem.Length -le 0 -or $saveItem.Length -gt 16777216 -or
           ($saveItem.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
    }
    if($AllowTrophyShadowFixture){
        if($m.private -or $write.Count -lt 2 -or !$write[-1].Groups['shadow'].Success){continue}
        $shadow=[regex]::Matches($text,"COOP_TROPHY_WORLD_QA_SHADOW_WRITTEN role=party_$Role seq=([1-9]\d*)(?=<)")
        if($shadow.Count -ne 1 -or $frontier.Count -lt 2 -or
           $shadow[0].Groups[1].Value -cne $frontier[-1].Groups[2].Value -or
           $shadow[0].Index -ge $write[-1].Index){continue}
    }
    if($AllowMarketShadowFixture){
        if($m.private -or $AllowTrophyShadowFixture -or $write.Count -ne 1){continue}
        $shadow=[regex]::Matches($text,"COOP_MARKET_QA_SHADOW_WRITTEN role=party_$Role (MCS1;[^<]+)(?=<)")
        if($shadow.Count -ne 1 -or $shadow[0].Index -le $write[-1].Index -or $text -match 'Script Error'){continue}
    }
    # The same verified role may finish more than one battle and replace its
    # paired campaign save in order. Never use an older receipt for that file.
    if($frontier.Count -lt 1 -or $agree.Count -ne $frontier.Count -or
       $write.Count -ne $frontier.Count -or $frontier.Count -gt 1024){continue}
    $complete=$true
    [uint64]$last=0
    for($i=0;$i -lt $frontier.Count;$i++){
        [uint64]$number=0
        if(![uint64]::TryParse($frontier[$i].Groups[2].Value,[ref]$number) -or $number -le $last -or
           $frontier[$i].Groups[2].Value -cne $agree[$i].Groups[1].Value -or
           ($live -and $write[$i].Groups['sequence'].Value -cne $frontier[$i].Groups[2].Value) -or
           $frontier[$i].Index -ge $agree[$i].Index -or $agree[$i].Index -ge $write[$i].Index -or
           ($i+1 -lt $frontier.Count -and $write[$i].Index -ge $frontier[$i+1].Index)){
            $complete=$false
            break
        }
        $last=$number
    }
    if(!$complete){continue}
    $prefix=$text.Substring(0,$write[-1].Index+$write[-1].Length)
    if($prefix -match 'COOP_QA_CAMPAIGN_JOURNEY_AGREEMENT_REJECT|COOP_QA_BOOTSTRAP_FAILED|Script Error'){continue}
    $found+=[pscustomobject]@{
        Role=$Role;SessionTag=$SessionTag;SessionBuild=$SessionBuild;WorldHash=$m.worldHash
        Run=$dir.FullName;Save=$save;Sha256=(Get-FileHash -LiteralPath $save).Hash
        Snapshot=$frontier[-1].Groups[1].Value;LocalTile=$write[-1].Groups['local'].Value;Generation=2
    }
}
if($found.Count -ne 1){throw 'There is no unique finished checkpoint for this role, session and build.'}
$found[0]
