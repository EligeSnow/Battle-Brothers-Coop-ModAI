[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an existing isolated two-role regression copy can receive a crossbow witness.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected BB test target.'}
}
function One([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing crossbow action seam: $a"}
    $s.Replace($a,$b)
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$d=@'
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$native=@'
							if (state.Role=="party_A" && q.Slot==3 && !("CrossbowQAComplete" in state))
							{
								if ("CrossbowQAFired" in state)
								{
									local qaReload=current.getSkills().getSkillByID("actives.reload_bolt"); if(!("CrossbowQAObserved" in state) || state.CrossbowQAObserved!=q.Epoch) { state.CrossbowQAObserved<-q.Epoch; this.logInfo("BB_COOP_CROSSBOW_QA_RELOAD_STATE ap="+current.getActionPoints()+" fat="+current.getFatigue()+" zoc="+current.getTile().hasZoneOfControlOtherThan(current.getAlliedFactions())+" usable="+(qaReload!=null && qaReload.isUsable())+" affordable="+(qaReload!=null && qaReload.isAffordable())); }
								local req=controls.query(current,current,1,null,null);
									if (controls.proposal("reload",req,this.Tactical,this.Const)!=null)
									{
										this.setActionStateBySkill(current,current.getSkills().getSkillByID("actives.reload_bolt"));
										sent=controls.pending()!=null;
									}
								}
								else
									foreach (row in state.Enemies)
									{
										if (row.Actor==null || !row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
										local dst=row.Actor.getTile(), req=controls.query(current,current,1,dst,"actives.shoot_bolt");
										if (controls.proposal("melee",req,this.Tactical,this.Const)==null) continue;
										this.setActionStateBySkill(current,current.getSkills().getSkillByID("actives.shoot_bolt"));
										this.executeEntitySkill(current,dst);
										sent=controls.pending()!=null;
										if(sent) break;
									}
							}
							foreach(skill in sent || !("CrossbowQAComplete" in state) ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$s=One $s $d $native
$a='					if (outcome != null)'
$b=@'
					if(outcome!=null && "Order" in outcome && outcome.Order.Query.Owner=="party_A" && outcome.Order.Query.Slot==3)
					{
						if (outcome.Kind=="melee" && outcome.Order.Query.Skill=="actives.shoot_bolt") state.CrossbowQAFired <- true;
						if (outcome.Kind=="reload")
						{
							if(!("CrossbowQAFired" in state)) throw "BB_COOP_CROSSBOW_RELOAD_WITHOUT_MATCHED_SHOT";
							state.CrossbowQAComplete <- true;
						}
					}
					if (outcome != null)
'@
$s=One $s $a $b
# Isolate stock reload from its normal melee-ZOC restriction. Preserve the
# actor, weapon, ammo and world roster; use the same flank on both role copies.
$scene=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
if($scene.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected crossbow scene'}
$src=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
$src=One $src 'local x = side == 0 ? (i == 0 ? 9 : 11)' 'local x = side == 0 ? (i == 0 ? 9 : (i == 2 ? 8 : 11))'
if($DryRun){'BB_COOP_CROSSBOW_FIRST_DRY=PASS no_write';return}
[IO.File]::WriteAllText($scene.FullName,$src)
[IO.File]::WriteAllText($f.FullName,$s)
& (Join-Path $PSScriptRoot 'test_bbcoop_crossbow_hotbar_role_overlay_qa.ps1') -Mod $r.FullName