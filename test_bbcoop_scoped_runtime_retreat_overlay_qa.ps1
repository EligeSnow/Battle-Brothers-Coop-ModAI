[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped retreat fixture.'
}
foreach($leaf in @('coop_scoped_retreat_order.nut','coop_retreat_admission.nut','coop_retreat_exit.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
}
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Scoped retreat fixture seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 3 ? 16 : (i == 2 ? 12 : 13));' 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 30 : (i == 3 ? 16 : (i == 2 ? 12 : 13)));'
$c=Replace-One $c 'if (side == 1 && i == 2)' 'if (side == 0 && i == 1) actor.getBaseProperties().Initiative=189;
                if (side == 1 && i == 0) this.Tactical.getTileSquare(31,15).removeObject();
                if (side == 1 && i == 2)'
$c=Replace-One $c 'enemy.getBaseProperties().Initiative = 177;' 'enemy.getBaseProperties().Initiative = 135;'
$t=Replace-One $t 'Rows=rows,Enemies=[{Slot=1,Actor=target}]},root,this.Tactical,this.Const))' 'Rows=rows,Enemies=[{Slot=1,Actor=target}],AllowRetreat=true},root,this.Tactical,this.Const))'
$t=Replace-One $t 'if (d.Phase == 1 || d.Phase == 3)' 'if (d.Phase == 1)'
$i=$t.IndexOf('						if (d.Phase == 2)',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'					}'+[char]10+'					local result=d.Driver.tick',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Scoped retreat input seam missing'}
$b=@'
						if (d.Phase == 2)
						{
							local edge=this.Tactical.getTileSquare(31,15);
							if (edge == null || actor.getTile().SquareCoords.X != 30 || this.coopRequestScopedRetreatFromUI() ||
								this.coopConfirmMoveFromUI(actor,edge) != (state.Role == "party_B"))
								throw "SCOPED_RETREAT_QA_EDGE_STEP";
						}
						if (d.Phase == 3)
						{
							d.Departing <- actor;
							d.Before <- { HP=actor.getHitpoints(), Count=this.Tactical.getRetreatRoster().getSize(),
								Enemy=target.getHitpoints(), Result=this.Tactical.Entities.m.LastCombatResult };
							if (state.Role == "party_B") this.topbar_options_onFleeButtonClicked();
							else if (this.coopRequestScopedRetreatFromUI()) throw "SCOPED_RETREAT_QA_UNOWNED";
							local picked=d.Controls.pending();
							if ((picked != null && picked.Kind == "retreat") != (state.Role == "party_B") ||
								this.coopRequestScopedRetreatFromUI()) throw "SCOPED_RETREAT_QA_BUTTON";
						}
'@
$t=$t.Substring(0,$i)+$b+$t.Substring($j)
$a=@'
							(d.Phase == 2 && (result.Kind != "melee" || result.Order.Query.Owner != "party_B" ||
							 result.After.HP >= result.Order.Before.HP)) ||
							(d.Phase == 3 && (result.Kind != "turn" || result.After.Owner != "enemy" ||
							 result.After.Slot != 1 || result.After.Epoch != "3")))
'@
$b=@'
							(d.Phase == 2 && (result.Kind != "move" || result.Order.Query.Owner != "party_B" || result.After.X != 31)) ||
							(d.Phase == 3 && (result.Kind != "retreat" || result.Order.Query.Owner != "party_B" ||
							 result.After.Out != "party_B:1" || result.After.Edge != "east" ||
							 result.After.Next != "party_A:2" || result.After.Epoch != "3")))
'@
$t=Replace-One $t $a $b
$a='						d.Phase+=1;'
$b=@'
						if (d.Phase == 3)
						{
							local saved=this.Tactical.getRetreatRoster(), before=d.Before, leaving=d.Departing, count=0;
							foreach (unit in saved.getAll()) if (unit.getID() == leaving.getID()) ++count;
							local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
							if (count != 1 || saved.getSize() != before.Count+1 || !leaving.isAlive() || leaving.isPlacedOnMap() ||
								leaving.getHitpoints() != before.HP || !target.isAlive() || target.getHitpoints() != before.Enemy ||
								this.Tactical.Entities.isCombatFinished() || this.Tactical.Entities.m.LastCombatResult != before.Result ||
								view == null || view.A.Id != state.Encounter || view.B.Id != state.Encounter ||
								this.World.State.isVisible() ||
								gate.canLocalOrder(turnbar.getActiveEntity(),turnbar.getActiveEntity(),"3") != (state.Role == "party_A"))
								throw "SCOPED_RETREAT_QA_NATIVE_END_STATE";
							this.logInfo("COOP_SCOPED_RETREAT_QA_STILL_ACTIVE role="+state.Role+" survivor=1 next=party_A:2");
						}
						d.Phase+=1;
'@
$t=Replace-One $t $a $b
$t=Replace-One $t 'else if (d.Phase == 4)' 'else if (d.Phase == 44)'

$t=Replace-One $t 'throw "SCOPED_ACTION_QA_WRONG_RESULT";' 'throw "SCOPED_ACTION_QA_WRONG_RESULT phase="+d.Phase+" "+result.Kind+";"+d.Channel.aftermath(result);'
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
