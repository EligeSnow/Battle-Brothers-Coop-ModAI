[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped AI fixture.'
}
foreach($leaf in @('coop_scoped_ai_turn.nut','coop_campaign_enemy_turn_qa.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
}
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Scoped AI fixture seam missing"}
    $Text.Replace($Old,$New)
}
$t=Replace-One $t 'if (d.Phase < 3)' 'if (d.Phase < 4)'
$t=Replace-One $t '(d.Controls.pending() != null) != (state.Role == "party_A")' '(d.Controls.pending() != null) != ((d.Phase == 1 && state.Role == "party_A") || (d.Phase == 3 && state.Role == "party_B"))'
$t=Replace-One $t 'if (d.Phase == 1)' 'if (d.Phase == 1 || d.Phase == 3)'
$t=Replace-One $t 'result.After.HP >= result.Order.Before.HP)))' 'result.After.HP >= result.Order.Before.HP)) ||
							(d.Phase == 3 && (result.Kind != "turn" || result.After.Owner != "enemy" ||
							 result.After.Slot != 1 || result.After.Epoch != "3")))'
$a=@'
				}
			}
			this.setInputLocked(true); // Engine witness, never a user session.
'@
$b=@'
				}
				else if (d.Phase == 4)
				{
					if (!("EnemyTurn" in d))
					{
						if (actor.isPlayerControlled() || actor.getID() != target.getID() || gate.m.LastEpoch != "3")
							throw "SCOPED_AI_QA_TURN_ORDER";
						d.EnemyTurn <- this.new("scripts/coop_scoped_ai_turn");
						this.logInfo("COOP_SCOPED_AI_QA_STARTED role="+state.Role+" pause="+this.m.IsGamePaused+
							" aiPause="+this.m.IsAIPaused+" finish="+this.m.IsBattleEnded+
							" eval="+actor.getAIAgent().isEvaluating());
						if (!d.EnemyTurn.configure({Role=state.Role, Battle=state.Encounter, Enemy=target,
							Epoch="3", Rows=rows, Gate=gate})) throw "SCOPED_AI_QA_CONFIGURE";
					}
					local finished=d.EnemyTurn.update(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					if (finished != null)
					{
						local before=finished.Before, after=finished.After;
						if (after.ap >= before.ap && after.x == before.x && after.y == before.y)
							throw "SCOPED_AI_QA_NO_EFFECT";
						if (before.hp == after.hp && before.armor == after.armor)
							throw "SCOPED_AI_QA_NO_NATIVE_DAMAGE";
						if (finished.Epoch != "4" || finished.Owner != "party_B" || finished.Slot != 3 ||
							gate.canLocalOrder(turnbar.getActiveEntity(),turnbar.getActiveEntity(),"4") != (state.Role == "party_B"))
							throw "SCOPED_AI_QA_NEXT_ACTOR";
						this.logInfo("COOP_SCOPED_AI_QA_FINISHED role="+state.Role+" AI1;ap="+before.ap+":"+after.ap+
							";hp="+before.hp+":"+after.hp+";armor="+before.armor+":"+after.armor+
							";enemy="+after.x+","+after.y+";next="+finished.Owner+":"+finished.Slot+";epoch="+finished.Epoch);
						d.Phase=5;
					}
				}
			}
			this.setInputLocked(true); // Engine witness, never a user session.
'@
$t=Replace-One $t $a $b

# Scoped input is still locked in this fixture. Preserve the normal tactical
# scene/camera/faction ticks rather than leaving AI animations waiting off-path.
$old=@'
			this.setInputLocked(true); // Engine witness, never a user session.
			this.Tactical.update();
			return;
'@
$new=@'
			this.setInputLocked(true); // Engine witness, never a user session.
			this.Tactical.CameraDirector.update();
			this.Tactical.getCamera().update();
			this.Tactical.update();
			this.updateScene();
			this.updateOrientationOverlays();
			this.updateCameraScrolling();
			this.m.Factions.update();
			return;
'@
$t=Replace-One $t $old $new
[IO.File]::WriteAllText($f,$t)
