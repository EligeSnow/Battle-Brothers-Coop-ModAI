[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
# Add after the network retreat fixture; this is deliberately not a gameplay
# shortcut. Copy coop_retreat_world_settlement.nut into the same staged role.
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $root) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa'){
    throw 'Only an isolated role-qa mod may receive this fixture'
}
$state=Join-Path $root 'scripts\states\tactical_state.nut'
$code=[IO.File]::ReadAllText($state).Replace("`r`n","`n")
$old='						p.RetreatNextActorProved <- true;'
$audit=@'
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
						local result=settled.applyOwn(snap,snap.Proof,p.Role,p.Battle,worldRoster);
						if (p.Role == "party_A")
						{
							if (result != null || worldRoster.getAll()[0].getHitpoints() != before)
								throw "BB_QA_RETREAT_SETTLEMENT_SCOPE";
						}
						else if (result == null || result.Count != 4 ||
							worldRoster.getAll()[0].getHitpoints() != snap.Rows[0].hp ||
							settled.applyOwn(snap,snap.Proof,p.Role,p.Battle,worldRoster) != null)
							throw "BB_QA_RETREAT_SETTLEMENT_NOT_APPLIED_ONCE";
						if (!enemy.isAlive() || !enemy.isPlacedOnMap() || this.World.Assets.getMoney() != money ||
							root.coopNativeWorldPhase() != "BATTLE")
							throw "BB_QA_RETREAT_SETTLEMENT_CHANGED_OUTSIDE_OWNER";
						this.logInfo("COOP_QA_RETREAT_SETTLEMENT_PASS role=" + p.Role);
'@
if([regex]::Matches($code,[regex]::Escape($old)).Count -ne 1){
    throw 'Expected settlement fixture seam was not found'
}
[IO.File]::WriteAllText($state,$code.Replace($old,$audit+"`n"+$old))
