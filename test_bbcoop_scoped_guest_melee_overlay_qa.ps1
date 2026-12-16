[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped melee fixture.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_melee_order.nut') -Destination (Join-Path $root 'scripts\coop_scoped_melee_order.nut')
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
$c=[IO.File]::ReadAllText($cf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Scoped guest melee fixture seam missing'}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 15 : (i == 3 ? 16 : (i == 2 ? 12 : 13)));' 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 3 ? 16 : (i == 2 ? 12 : 13));'
$c=Replace-One $c 'if (i == 0) actor.getBaseProperties().Initiative = side == 0 ? 235 : 205;' 'if (i == 0) { actor.getBaseProperties().Initiative = side == 0 ? 235 : 205; if (side == 1) actor.getBaseProperties().MeleeSkill=95; }'
$i=$t.IndexOf('					local bActor=h.Next.Actor;',[StringComparison]::Ordinal)
$j=$t.IndexOf("`n				}`n			}`n			this.setInputLocked(true); // Engine witness, never a user session.",[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Guest melee next actor seam missing'}
$replay=@'
					local bActor=h.Next.Actor, target=this.m.Scenario.getQAEnemy();
					if (!("Melee" in h))
					{
						h.Melee <- {Core=this.new("scripts/coop_scoped_melee_order"), Choice=null,
							Revision=null, Sent=false, Applied=null, Reported=false, At=this.Time.getRealTimeF()};
						local run=h.Melee;
						local query=function(tile,skill)
						{
							return { Gate=gate, Battle=state.Encounter, Epoch="2", Owner="party_B", Slot=1,
								Nonce=31, Actor=bActor, Active=turnbar.getActiveEntity(), Rows=rows,
								Enemies=[{Slot=1,Actor=target}], TargetSlot=1, TargetTile=tile, Skill=skill };
						};
						run.Query <- query;
						root.CoopScopedAttackIntent <- function(unit,tile,skill)
						{
							if (run.Choice != null || unit == null || unit.getID() != bActor.getID()) return false;
							local q=query(tile,skill), plan=run.Core.plan(q,this.Const);
							if (plan == null) return false;
							run.Choice={Q=q,Plan=plan};
							return true;
						}.bindenv(this);
						local good=null;
						foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
							if (run.Core.plan(query(target.getTile(),skill),this.Const) != null)
							{
								good=skill;
								break;
							}
						if (good == null || this.coopConfirmScopedAttackFromUI(bActor,bActor.getTile(),good) ||
							this.coopConfirmScopedAttackFromUI(bActor,target.getTile(),good) != (state.Role == "party_B") ||
							this.coopConfirmScopedAttackFromUI(bActor,target.getTile(),good))
							throw "SCOPED_MELEE_QA_INPUT";
					}
					local run=h.Melee;
					if (!run.Reported && this.Time.getRealTimeF()-run.At > 17.0) throw "SCOPED_MELEE_QA_TIMEOUT";
					local stringify=function(q,plan)
					{
						local at=plan.Tile.SquareCoords;
						return "TA1;seed="+seed+";battle="+state.Encounter+";epoch=2;company=party_B;slot=1;nonce=191;kind=attack;skill="+q.Skill+
							";x="+at.X+";y="+at.Y+";hp="+plan.HP+";ap="+plan.AP+";fat="+bActor.getFatigue();
					};
					local prefix="NPSB1;rev=0;SCOPED_GUEST_MELEE1;seed="+seed+";";
					if (run.Applied == null)
					{
						local go=false;
						if (state.Role == "party_B")
						{
							if (!run.Sent) run.Sent=root.coopNativePublishGuestTactical(stringify(run.Choice.Q,run.Choice.Plan)) == "QUEUED";
							else
							{
								local wire=root.coopNativeNextNpcEntityStream();
								if (wire != "UNAVAILABLE" && wire != prefix+run.Choice.Plan.Wire)
									throw "SCOPED_MELEE_QA_GUEST_COMMIT";
								go=wire == prefix+run.Choice.Plan.Wire;
							}
						}
						else if (run.Choice == null)
						{
							local wire=root.coopNativeTakeGuestTactical();
							if (wire != "UNAVAILABLE")
							{
								local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(wire,59);
								if (f.len() != 14 || f[8].find("skill=") != 0 || f[9].find("x=") != 0 || f[10].find("y=") != 0 ||
									!codec.boundedDecimal(f[9].slice(2),"255") || !codec.boundedDecimal(f[10].slice(2),"255"))
									throw "SCOPED_MELEE_QA_MALFORMED";
								local tile=this.Tactical.getTileSquare(f[9].slice(2).tointeger(),f[10].slice(2).tointeger());
								local q=run.Query(tile,f[8].slice(6)), plan=run.Core.plan(q,this.Const);
								if (plan == null || stringify(q,plan) != wire) throw "SCOPED_MELEE_QA_FOREIGN_TARGET";
								run.Choice={Q=q,Plan=plan};
							}
						}
						else if (run.Revision == null)
						{
							local out=root.coopNativePublishNpcEntityStream(prefix+run.Choice.Plan.Wire);
							if (out.slice(0,7) == "QUEUED:") run.Revision=out.slice(7);
						}
						else go=root.coopNativeNpcEntityStreamAckedRevision() == run.Revision;
						if (go)
						{
							local head=target.getArmor(this.Const.BodyPart.Head).tointeger();
							local armor=target.getArmor(this.Const.BodyPart.Body).tointeger();
							local seedSwing=function(wire){this.Math.seedRandomString("BBATTACKQA3");}.bindenv(this);
							if (run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire+";extra=1",this.Const) != null)
								throw "SCOPED_MELEE_QA_CHANGED_ORDER";
							local result=run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire,this.Const,seedSwing);
							if (result == null || run.Core.apply(run.Choice.Q,run.Choice.Plan.Wire,this.Const) != null)
								throw "SCOPED_MELEE_QA_NATIVE_MELEE";
							run.Applied={AP=result.AP,HP=result.HP,Head=head,Armor=armor};
						}
					}
					if (run.Applied != null && !run.Reported)
					{
						local hp=target.getHitpoints(), head=target.getArmor(this.Const.BodyPart.Head).tointeger(),
							armor=target.getArmor(this.Const.BodyPart.Body).tointeger(), ap=bActor.getActionPoints();
						local before=run.Applied;
						if (ap < before.AP && (hp < before.HP || head < before.Head || armor < before.Armor))
						{
							local digest=(hp*13 + head*17 + armor*19)%65521;
							local proof="TA1;seed="+seed+";battle="+state.Encounter+
								";epoch=2;company=party_B;slot=1;nonce=192;kind=ai-receipt;ap="+ap+";fat="+bActor.getFatigue()+";stamp="+digest;
							if (state.Role == "party_B") run.Reported=root.coopNativePublishGuestTactical(proof) == "QUEUED";
							else
							{
								local got=root.coopNativeTakeGuestTactical();
								if (got != "UNAVAILABLE" && got != proof) throw "SCOPED_MELEE_QA_DAMAGE_DIFFERS";
								run.Reported=got == proof;
							}
							if (run.Reported) this.logInfo("COOP_SCOPED_MELEE_QA_HIT role="+state.Role+" MELEE1;skill="+
								run.Choice.Q.Skill+";hp="+hp+";head="+head+";armor="+armor+";ap="+ap+";fat="+bActor.getFatigue());
						}
					}
'@
$t=$t.Substring(0,$i)+$replay+$t.Substring($j)
$a=@'
	function executeEntitySkill( _activeEntity, _targetTile )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
'@
$b=@'
	function coopConfirmScopedAttackFromUI( _actor, _tile, _skill )
	{
		local root=this.getroottable();
		if (!("CoopScopedAttackIntent" in root) || _tile == null || !this.coopCanLocalInput(_actor))
			return false;
		return root.CoopScopedAttackIntent(_actor,_tile,_skill);
	}

	function executeEntitySkill( _activeEntity, _targetTile )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
		if ("CoopScopedAttackIntent" in this.getroottable())
		{
			this.coopConfirmScopedAttackFromUI(_activeEntity,_targetTile,this.m.SelectedSkillID);
			return;
		}
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
