[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
# Add after the network retreat fixture, not after its settlement-only test.
# The separate withdrawal world-state overlay and authored settlement module
# must also be loaded into this isolated role.
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $root) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa'){
    throw 'Only an isolated role-qa mod may receive this fixture'
}
$state=Join-Path $root 'scripts\states\tactical_state.nut'
$code=[IO.File]::ReadAllText($state).Replace("`r`n","`n")
$first='						p.RetreatNextActorProved <- true;'
$second="				this.Tactical.update();`n				return;`n			}`n			if (p.Role == `"party_A`" && !(`"RetreatInbox`" in p)"
$body1=@'
						// Settlement-only fixture setup; the earlier real network retreat is unchanged.
						local rows = this.m.Scenario.getQARows();
						local retire = this.Tactical.getRetreatRoster();
						local settled = this.new("scripts/coop_retreat_world_settlement");
						if (settled.capture(rows,retire,"party_B",p.Battle) != null)
							throw "BB_QA_RETREAT_INCOMPLETE_AS_SETTLED";
						local guestMarker = null;
						foreach(row in rows)
						{
							if (row.Company != "party_B") continue;
							if (row.Slot == 1) guestMarker = row.Actor;
							if (!row.Actor.isPlacedOnMap()) continue;
							row.Actor.m.IsTurnDone = true;
							row.Actor.m.IsAbleToDie = false;
							retire.add(row.Actor);
							row.Actor.removeFromMap();
							if (this.Tactical.TurnSequenceBar.getCurrentEntities().find(row.Actor) != null)
								this.Tactical.TurnSequenceBar.removeEntity(row.Actor);
						}
						if (guestMarker == null || guestMarker.getHitpoints() < 3)
							throw "BB_QA_RETREAT_SETTLEMENT_INVALID_FIXTURE";
						guestMarker.setHitpoints(guestMarker.getHitpoints()-1);
						local snap=settled.capture(rows,retire,"party_B",p.Battle);
						if (snap == null || snap.Rows.len() != 4) throw "BB_QA_RETREAT_CAPTURE_FAILED";
						local worldRoster = this.World.getPlayerRoster();
						local money = this.World.Assets.getMoney();
						local enemy = this.m.Scenario.getQAEnemy();
						local before = worldRoster.getAll()[0].getHitpoints();
						if (settled.applyOwn(snap,snap.Proof+";extra=1",p.Role,p.Battle,worldRoster) != null ||
							worldRoster.getAll()[0].getHitpoints() != before)
							throw "BB_QA_RETREAT_SETTLEMENT_BAD_WITNESS";
						if (!enemy.isAlive() || !enemy.isPlacedOnMap() || this.World.Assets.getMoney() != money ||
							root.coopNativeWorldPhase() != "BATTLE")
							throw "BB_QA_RETREAT_SETTLEMENT_CHANGED_OUTSIDE_OWNER";
						p.WorldWithdrawal <- { Report=snap, At=this.Time.getRealTimeF(), Revision=null, Received=false };
'@
$body2=@'
				if ("WorldWithdrawal" in p && !p.WorldWithdrawal.Received)
				{
					local state = p.WorldWithdrawal;
					local commit = "NPSB1;rev=0;TACTICAL_RETREAT_SETTLEMENT1;seed=" + root.coopNativeSessionSeed() + ";" + state.Report.Proof;
					if (this.Time.getRealTimeF() - state.At > 18.0) throw "BB_QA_RETREAT_RETURN_TIMEOUT";
					if (p.Role == "party_A")
					{
						if (state.Revision == null)
						{
							local reply = root.coopNativePublishNpcEntityStream(commit);
							if (reply.slice(0,7) == "QUEUED:") state.Revision = reply.slice(7);
						}
						else if (root.coopNativeNpcEntityStreamAckedRevision() == state.Revision)
						{
							if (this.Tactical.Entities.isCombatFinished() || root.coopNativeWorldPhase() != "BATTLE" ||
								!this.m.Scenario.getQAEnemy().isAlive()) throw "BB_QA_RETREAT_HOST_WAS_ENDED";
							state.Received = true;
							this.logInfo("COOP_QA_RETREAT_HOST_STILL_IN_BATTLE");
						}
					}
					else
					{
						local wire = root.coopNativeNextNpcEntityStream();
						if (wire != "UNAVAILABLE")
						{
							if (wire != commit) throw "BB_QA_RETREAT_WORLD_WITNESS_DIFFERS";
							state.Received = true;
							p.RetreatWorldExit <- { Role=p.Role, Battle=p.Battle, Snapshot=state.Report, Receipt=state.Report.Proof };
							this.exitTactical();
						}
					}
				}
'@
foreach($mark in $first,$second){
    if([regex]::Matches($code,[regex]::Escape($mark)).Count -ne 1){
        throw 'Expected world-return fixture seam was not found'
    }
}
$code=$code.Replace($first,$body1+"`n"+$first)
$code=$code.Replace($second,$body2+"`n"+$second)
[IO.File]::WriteAllText($state,$code)
