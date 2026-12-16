[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable installed preview role may receive the input probe.'
}
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Installed preview input seam changed"}
    $Text.Replace($Old,$New)
}
$a=@'
					state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
'@
$b=@'
					local current=this.Tactical.TurnSequenceBar.getActiveEntity();
					if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();
					if (this.Time.getRealTimeF()-state.PreviewProbeAt >= (state.Role == "party_A" ? 4.0 : 1.5) && !("PreviewProbeAwake" in state))
					{
						if (state.Driver.m.Channel.m.Flight != null || state.Driver.m.Controls.pending() != null ||
							!enemy.isAlive() || root.CoopTacticalOwnership.m.LastEpoch != "1")
							throw "INSTALLED_PREVIEW_QA_AUTOMATIC_INPUT";
						state.PreviewProbeAwake <- true;
						this.logInfo("COOP_PREVIEW_IDLE_CONFIRMED role="+state.Role);
					}
					if ("PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical) && enemy.isAlive())
					{
						local controls=state.Driver.m.Controls, tile=enemy.getTile(), own=current.getTile(), sent=false;
						local q=controls.query(current,current,1,tile,null);
						if (q != null)
						{
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
							{
								q.Skill=skill;
								if (controls.proposal("melee",q,this.Tactical,this.Const) == null) continue;
								this.m.SelectedSkillID=skill;
								this.executeEntitySkill(current,tile);
								sent=controls.pending() != null;
								if (sent) break;
							}
							if (!sent)
							{
								local distance=own.getDistanceTo(tile), candidate=null;
								for (local d=0;d<6;++d)
								{
									if (!own.hasNextTile(d)) continue;
									local neighbor=own.getNextTile(d);
									if (neighbor == null || neighbor.getDistanceTo(tile) >= distance) continue;
									local request=controls.query(current,current,1,neighbor,null);
									if (controls.proposal("move",request,this.Tactical,this.Const) == null) continue;
									candidate=neighbor;
									distance=neighbor.getDistanceTo(tile);
								}
								if (candidate != null) sent=this.coopConfirmMoveFromUI(current,candidate);
							}
							if (!sent) this.Tactical.TurnSequenceBar.onNextTurnButtonPressed();
						}
					}
					local outcome=state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					if (outcome != null)
						this.logInfo("COOP_PREVIEW_QA_ACTION role="+state.Role+" kind="+outcome.Kind+" epoch="+
							root.CoopTacticalOwnership.m.LastEpoch);
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($f,$t)
