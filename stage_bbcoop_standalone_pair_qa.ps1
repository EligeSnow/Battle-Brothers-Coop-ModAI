[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$HostRun,[Parameter(Mandatory=$true)][string]$GuestRun)
$ErrorActionPreference='Stop'
$root='C:\Games\Battle Brothers - COOP TEST'
$b=Join-Path $root 'local\coop-campaign-1.5.0.15-build'
$roleRoot=Join-Path $b 'role-qa'
$qaRoot=Join-Path $b 'qa-runs'
$exe=Join-Path $root 'win32\BattleBrothers.exe'
$from=@{};$meta=@{}
foreach($pair in @(@('A',$HostRun),@('B',$GuestRun))){
    $s=$pair[0];$r=(Resolve-Path -LiteralPath $pair[1]).ProviderPath
    if((Split-Path -Parent $r) -cne $roleRoot -or (Split-Path -Leaf $r) -cnotmatch "^\d{8}-\d{6}-$s-[a-f0-9]{8}$" -or
       ((Get-Item -LiteralPath $r).Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Only exact disposable standalone roles may be staged.'
    }
    $m=Get-Content -Raw -LiteralPath (Join-Path $r 'manifest.json') | ConvertFrom-Json
    if($m.run -cne $r -or $m.role -cne $s -or $m.testExe -cne $exe -or $m.private -or !$m.journeyAgreementDemo){
        throw 'The reviewed loopback role manifest does not match.'
    }
    $from[$s]=$r
    $meta[$s]=$m
}
$a=$meta.A;$g=$meta.B
if($a.worldHash -cne $g.worldHash -or $a.port -ne $g.port -or $a.local -cne $g.peer -or $a.peer -cne $g.local -or
   $a.local -notmatch '^127\.' -or $g.local -notmatch '^127\.' -or $a.local -ceq $g.local -or
   [bool]$a.coopMenuDemo -ne [bool]$g.coopMenuDemo -or
   [string]$a.sessionTag -cne [string]$g.sessionTag -or [string]$a.sessionBuild -cne [string]$g.sessionBuild){
    throw 'The two completed roles do not describe the same isolated game session.'
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Both original roles must be closed before their saves are copied.'}
$clock=Get-Date -Format 'yyyyMMdd-HHmmss'
$staged=Join-Path $qaRoot ("$clock-"+(Get-Random -Minimum 1000 -Maximum 9999))
if(Test-Path -LiteralPath $staged){throw 'Isolated handoff name is already in use.'}
$null=New-Item -Path $staged -ItemType Directory
foreach($role in 'A','B'){
    $relative='profile\Documents\Battle Brothers'
    $source=Join-Path $from[$role] $relative
    $target=Join-Path (Join-Path $staged $role) $relative
    $null=New-Item -Path (Join-Path $target 'savegames') -ItemType Directory -Force
    foreach($part in @('log.html',"savegames\bbcoop_qa_campaign_result_$role.sav","savegames\bbcoop_qa_campaign_journey_$role.sav")){
        $item=Get-Item -LiteralPath (Join-Path $source $part)
        if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Redirected save or witness.'}
        $to=Join-Path $target $part
        Copy-Item -LiteralPath $item.FullName -Destination $to
        if((Get-FileHash -LiteralPath $item.FullName).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
            throw 'Test save changed during transfer into rejoin staging.'
        }
    }
}
@{
    run=$staged; testExe=$exe; seed=20261206; worldPhase=$true; worldTravel=$true
    nativeLoot=$true; gearResult=$true; variableRoster=$true; worldOpponent=$true
    sharedPatrol=$true; protectBattleSettlement=$true; postPatrolTravel=$true
    journeyCheckpoint=$true; agreeJourneyCheckpoint=$true; journeyAgreementTransportFrontier=$true
    reviewedStandalonePair=$true; worldHash=$a.worldHash; sessionTag=$a.sessionTag; sessionBuild=$a.sessionBuild
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $staged 'manifest.json') -Encoding utf8
& (Join-Path $PSScriptRoot 'verify_campaign_settlement_preflight_qa.ps1') $staged
& (Join-Path $PSScriptRoot 'verify_campaign_journey_agreement_qa.ps1') $staged -RequireTransportFrontier
"BB_STANDALONE_PAIR_STAGED=$staged"
