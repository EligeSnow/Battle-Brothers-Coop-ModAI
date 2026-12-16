[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$RequireCasualty)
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
					if (this.m.IsEnemyRetreatDialogShown && !("PreviewLocalRetreatObserved" in state))
					{
						state.PreviewLocalRetreatObserved <- true;
						this.logInfo("COOP_PREVIEW_QA_LOCAL_RETREAT_MODAL role="+state.Role+
							" busy="+this.Tactical.TurnSequenceBar.m.IsBusy);
					}
					if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();
					if (this.Time.getRealTimeF()-state.PreviewProbeAt >= (state.Role == "party_A" ? 4.0 : 1.5) && !("PreviewProbeAwake" in state))
					{
						if (state.Driver.m.Channel.m.Flight != null || state.Driver.m.Controls.pending() != null ||
							!enemy.isAlive() || root.CoopTacticalOwnership.m.LastEpoch != "1")
							throw "INSTALLED_PREVIEW_QA_AUTOMATIC_INPUT";
						state.PreviewProbeAwake <- true;
						this.logInfo("COOP_PREVIEW_IDLE_CONFIRMED role="+state.Role);
					}
					local mark=null, nearest=999;
					if (current != null && current.isPlacedOnMap())
					{
						local rows="Enemies" in state ? state.Enemies : [{Actor=enemy}];
						foreach (row in rows)
							if (row.Actor != null && row.Actor.isAlive() && row.Actor.isPlacedOnMap())
							{
								local distance=current.getTile().getDistanceTo(row.Actor.getTile());
								if (distance < nearest) { nearest=distance; mark=row.Actor; }
							}
					}
					if ("PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical) && mark != null)
					{
						local controls=state.Driver.m.Controls, tile=mark.getTile(), own=current.getTile(), sent=false;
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
$route=@'
					if (!routed)
						state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
							function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
'@
if($t.Contains($route.Replace([string][char]13,''))){
    $a=$route.Replace([string][char]13,'')
    $b=$b.Replace('local outcome=state.Driver.tick','local outcome=routed ? null : state.Driver.tick')
}
$t=Replace-One $t $a $b
if($RequireCasualty){
    $line='                    if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();'.Replace('    ',[string][char]9)
    $forced=@'
					if (!("PreviewProbeAt" in state))
					{
						local exercised=false;
						foreach (row in this.m.Scenario.getQARows())
							if (row.Company == "party_B" && row.Slot == 3 && row.Actor.isAlive())
							{
								// Test-only damage baseline; death still requires an actual enemy strike.
								row.Actor.setHitpoints(1);
								exercised=true;
							}
						if (!exercised) throw "INSTALLED_PREVIEW_QA_NO_CASUALTY_CANDIDATE";
						state.PreviewProbeAt <- this.Time.getRealTimeF();
					}
'@
    $t=Replace-One $t $line ($forced.Replace([string][char]13,''))
    $handoff=Join-Path $root 'scripts\coop_scoped_turn_handoff.nut'
    $local=[IO.File]::ReadAllText($handoff).Replace([string][char]13,'')
    $start=@"
        _turnbar.initNextTurn();
        return true;
"@
    $defer=@"
        // During this isolated test, make the first native advance attempt
        // return without consuming its permit, just like a locked animation.
        if (!("QADeferredTurn" in this.m)) this.m.QADeferredTurn <- true;
        else _turnbar.initNextTurn();
        return true;
"@
    $local=Replace-One $local ($start.Replace([string][char]13,'')) ($defer.Replace([string][char]13,''))
    [IO.File]::WriteAllText($handoff,$local)
    $marker='                    if (outcome != null)'.Replace('    ',[string][char]9)
    $proof=@'
					if (outcome != null && outcome.Kind == "turn" &&
						"QADeferredTurn" in state.Driver.m.Controls.m.Turn.m && !("PreviewDeferredTurnProof" in state))
					{
						state.PreviewDeferredTurnProof <- true;
						this.logInfo("COOP_PREVIEW_QA_DEFERRED_TURN role="+state.Role);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $marker ($proof.Replace([string][char]13,''))
}
[IO.File]::WriteAllText($f,$t)
