[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the moving target fixture.'
}
$f=Join-Path $root 'scripts\states\world_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Old,[string]$New) {
    if([regex]::Matches($script:t,[regex]::Escape($Old)).Count -ne 1){throw "Moving target fixture seam missing: $Old"}
    $script:t=$script:t.Replace($Old,$New)
}
Replace-One 'local start=this.World.getTile(119,-4), actor=this.getPlayer();' 'local start=this.World.getTile(117,-4), actor=this.getPlayer();'
Replace-One 'source.PursuitStart <- start.ID;' 'source.PursuitStart <- start.ID;
					source.PinnedTarget <- source.Marker.getTile().ID;'
$a='				local stage=source.Pursuit.chase(actor,source.Marker,this.World,this.Const,this.Time,clock,1);'
$b=@'
				if (!("FirstStepSent" in source) && actor.getTile().ID != source.PursuitStart)
				{
					local cue="QC1;seed="+seed+";rev=2;offer="+source.HostID+";nonce=772";
					if (_root.coopNativePublishGuestTactical(cue) == "QUEUED")
					{
						source.FirstStepSent <- true;
						source.FirstPursuitGoal <- source.Pursuit.m.Goal;
					}
				}
				if ("FirstStepSent" in source && !("Retargeted" in source))
				{
					local newer=_root.coopNativeRemoteHostileMap();
					local fresh=source.HostileMap.decode(newer,this.World);
					if (fresh != null && fresh.Seq == "2")
					{
						if (!source.HostileMap.apply(newer,this.World) || source.HostileMap.get(source.HostID) != source.Marker ||
							source.Marker.getTile().ID == source.PinnedTarget || source.FirstPursuitGoal == null)
							throw "PURSUIT_MOVE_QA_WRONG_MARKER";
						source.Retargeted <- true;
					}
				}
				local stage=source.Pursuit.chase(actor,source.Marker,this.World,this.Const,this.Time,clock,1);
				if (!("Retargeted" in source)) return false;
				local dst=source.Marker.getTile().Coords;
				if (stage == "moving" && source.Pursuit.m.Goal == dst.X+","+dst.Y &&
					source.Pursuit.m.Goal != source.FirstPursuitGoal && !("RetargetLogged" in source))
				{
					source.RetargetLogged <- true;
					this.logInfo("COOP_PURSUIT_MOVE_QA_REROUTED from="+source.FirstPursuitGoal+" to="+source.Pursuit.m.Goal);
				}
				if (stage == "in-range" && !("RetargetLogged" in source)) throw "PURSUIT_MOVE_QA_NO_REPATH";
'@
Replace-One $a $b
Replace-One 'source.HostileMap.capture("2",[source.NPC,source.SideTarget])' 'source.HostileMap.capture("3",[source.NPC,source.SideTarget])'
$a='						if (!("AuthorizedPursuit" in source)) return false;'
$b=@'
						if (!("AuthorizedPursuit" in source)) return false;
						if (!("MovedPursuitTarget" in source))
						{
							local cue=_root.coopNativeTakeGuestTactical();
							if (cue == "UNAVAILABLE") return false;
							if (cue != "QC1;seed="+seed+";rev=2;offer="+source.HostID+";nonce=772")
								throw "PURSUIT_MOVE_QA_WRONG_CUE";
							local shifted=null, here=source.NPC.getTile();
							foreach (pair in [[123,-3],[124,-5],[123,-5]])
							{
								local candidate=this.World.getTile(pair[0],pair[1]);
								if (candidate == null || candidate.ID == here.ID || candidate.getDistanceTo(localTile) > 2 ||
									candidate.Type != here.Type || candidate.Coords.X <= 122) continue;
								shifted=candidate;
								break;
							}
							if (shifted == null) throw "PURSUIT_MOVE_QA_NO_TEST_TILE";
							source.NPC.setPos(this.createVec(shifted.Pos.X,shifted.Pos.Y));
							local doc=source.HostileMap.capture("2",[source.NPC,source.SideTarget]);
							if (doc == null || _root.coopNativePublishHostileMap(doc) != "QUEUED")
								throw "PURSUIT_MOVE_QA_PUBLISH";
							source.MovedPursuitTarget <- true;
							this.logInfo("COOP_PURSUIT_MOVE_QA_HOST_CHANGED x="+shifted.Coords.X+" y="+shifted.Coords.Y);
							return false;
						}
'@
Replace-One $a $b
Replace-One 'COOP_HOSTILE_MAP_QA_HOST count=2 seq=2' 'COOP_HOSTILE_MAP_QA_HOST count=2 seq=3'
Replace-One 'if (update == null || update.Seq != "2") return;' 'if (update == null || update.Seq != "3") return;'
Replace-One 'COOP_HOSTILE_MAP_QA_GUEST count=2 moved=1 primary=unchanged' 'COOP_HOSTILE_MAP_QA_GUEST count=2 moved=1 primary=updated'
[IO.File]::WriteAllText($f,$t)
