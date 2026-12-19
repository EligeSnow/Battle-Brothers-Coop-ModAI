[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Mod,
    [Parameter(Mandatory=$true)][ValidateSet('spearwall','shieldwall','knockback','splitshield','crossbow','bows','twohand','hammer','status','reach','gun','recover','tools')][string]$Case,
    [switch]$DryRun
)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Weapon bench only permitted in a disposable generated role, not the normal campaign or an installer.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected test role.'}
}
$leaf=Join-Path $r.FullName 'scripts\coop_weapon_bench_qa.nut'
if(Test-Path -LiteralPath $leaf){throw 'Weapon bench already staged.'}
$s=[IO.File]::ReadAllText($f.FullName)
$a='this.logInfo("COOP_QA_CAMPAIGN_TACTICAL_SPAWNED fighters="'
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1 -or $s.Contains('BB_COOP_WEAPON_BENCH_SETUP')){throw 'Wrong test scenario seam.'}
$hook='if (!this.new("scripts/coop_weapon_bench_qa").setup("'+$Case.ToLowerInvariant()+'",this.m.Rows,this.getQAEnemy())) throw "BB_COOP_WEAPON_BENCH_SETUP";'
$next=$s.Replace($a,$hook+[Environment]::NewLine+'        '+$a)
if($DryRun){'BB_COOP_WEAPON_BENCH_DRY=PASS no_write';return}
$source=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\qa\coop_weapon_bench_qa.nut')).Path
[IO.File]::Copy($source,$leaf,$false)
[IO.File]::WriteAllText($f.FullName,$next,[Text.UTF8Encoding]::new($false))
"BB_COOP_WEAPON_BENCH_STAGE=PASS case=$Case"
