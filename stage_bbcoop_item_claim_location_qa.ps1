[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$FixtureItems)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy activation QA path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage this location trophy QA.'
}
$dir=Checked (Join-Path $r.FullName 'scripts')
$f=Checked (Join-Path $dir.FullName 'states\tactical_state.nut')
if($f.PSIsContainer -or $f.Length -gt 1MB){throw 'Unexpected generated tactical state.'}
$copies=@()
foreach($name in @('coop_item_claim_location_qa.nut','coop_item_claim_stock_factory.nut',
    'coop_item_claim_native_provider.nut','coop_item_claim_live_bind.nut',
    'coop_item_claim_projection_wire.nut','coop_item_claim_world_deposit.nut')){
    $src=Checked (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $dst=Join-Path $dir.FullName $name
    if($src.PSIsContainer -or $src.Length -gt 40KB -or (Test-Path -LiteralPath $dst)){throw 'Unexpected trophy QA adapter path.'}
    $copies+=@{Src=$src.FullName;Dst=$dst}
}
& (Join-Path $PSScriptRoot 'stage_bbcoop_item_claim_phase_qa.ps1') -Mod $r.FullName
& (Join-Path $PSScriptRoot 'stage_bbcoop_item_claim_world_handoff_qa.ps1') -Mod $r.FullName
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a=@'
					local trophyGate=("CoopTrophyReturnQA" in root) && ("LocationResult" in state);
'@
$b=@'
					if (("LocationResult" in state) && !("CoopTrophyReturnQA" in root))
					{
						local pilot=this.new("scripts/coop_item_claim_location_qa");
						if(!pilot.configure("BB-COOP-ITEM-CLAIM-LOCATION-QA-1",__FIXTURE__))
							throw "COOP_TROPHY_LOCATION_QA_INIT";
						root.CoopTrophyReturnQA <- pilot;
					}
					local trophyGate=("CoopTrophyReturnQA" in root) && ("LocationResult" in state);
'@
$a=$a.Replace([string][char]13,'')
$b=$b.Replace([string][char]13,'').Replace('__FIXTURE__',$(if($FixtureItems){'true'}else{'false'}))
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected activation seam.'}
foreach($copy in $copies){[IO.File]::Copy($copy.Src,$copy.Dst,$false)}
[IO.File]::WriteAllText($f.FullName,$s.Replace($a,$b))
'BB_COOP_TROPHY_LOCATION_QA_STAGE=PASS guarded_tactical_and_world'
