[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath $Path
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy coordinator QA path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated GUI QA role can stage the trophy coordinator.'
}
$f=Checked (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
if($f.PSIsContainer -or $f.Length -gt 1MB){throw 'Unexpected tactical state.'}
$s=[IO.File]::ReadAllText($f.FullName)
$a=@'
					if (state.Flow.readyToReturn(root))
					{
						state.Left <- true;
						this.exitTactical();
						return;
					}
'@
$b=@'
					local trophyGate=("CoopTrophyReturnQA" in root) && ("LocationResult" in state);
					if ((trophyGate && state.Flow.m.Closed) || state.Flow.readyToReturn(root))
					{
						if (trophyGate)
						{
							// The opt-in provider must also suppress stock owner-only
							// item settlement and hand a validated plan to world return.
							// Any missing or ambiguous result holds this layer.
							local phase="FROZEN";
							try
							{
								if (!("CoopTrophyServices" in state))
								{
									// Engine globals resolve in the owning script environment,
									// not by indexing a TacticalState instance from another module.
									state.CoopTrophyServices <- {
										m=this.m, Stash=this.World.Assets.getStash(), Tactical=this.Tactical,
										Const=this.Const, IO=this.IO, Time=this.Time, Tooltip=this.Tooltip, Cursor=this.Cursor,
										new=function(path){return this.new(path);}.bindenv(this),
										setInputLocked=function(value){this.setInputLocked(value);}.bindenv(this),
										isInLoadingScreen=function(){return this.isInLoadingScreen();}.bindenv(this),
										tactical_combat_result_screen_onQueryCombatInformation=
											function(){return this.tactical_combat_result_screen_onQueryCombatInformation();}.bindenv(this),
										logWarning=function(message){this.logWarning(message);}.bindenv(this)
									};
								}
								if (!("CoopTrophyFrozenLogged" in state))
									phase=root.CoopTrophyReturnQA.tick(root,state.CoopTrophyServices,state);
							}
							catch (e) { this.logWarning("COOP_TROPHY_LOCATION_QA_EXCEPTION "+e); }
							if (phase!="READY")
							{
								if (phase!="WAIT" && !("CoopTrophyFrozenLogged" in state))
								{
									state.CoopTrophyFrozenLogged <- true;
									this.logWarning("COOP_TROPHY_RETURN_QA_FROZEN role="+state.Role);
								}
								this.setInputLocked(true);
								return;
							}
						}
						state.Left <- true;
						this.exitTactical();
						return;
					}
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s.Replace([string][char]13,''),[regex]::Escape($a)).Count -ne 1 -or $s.Contains('CoopTrophyReturnQA')){
    throw 'Unexpected v9 confirmed victory to tactical exit seam.'
}
$copies=@()
foreach($name in @('coop_item_claim_phase.nut','coop_item_claim_wire.nut','coop_item_trophy_split.nut','coop_item_claim_ledger.nut')){
    $src=Checked (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $dst=Join-Path $r.FullName ('scripts\'+$name)
    if($src.PSIsContainer -or $src.Length -gt 32KB -or (Test-Path -LiteralPath $dst)){throw 'Unexpected trophy QA adapter path.'}
    $copies+=@{Src=$src.FullName;Dst=$dst}
}
& (Join-Path $PSScriptRoot 'stage_bbcoop_item_claim_screen_qa.ps1') -Mod $r.FullName
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'The screen staging unexpectedly moved the victory seam.'}
foreach($copy in $copies){[IO.File]::Copy($copy.Src,$copy.Dst,$false)}
[IO.File]::WriteAllText($f.FullName,$s.Replace($a,$b))
'BB_LOOT_CLAIM_PHASE_STAGE=PASS confirmed_victory_gate location_only stock_path_when_off'
