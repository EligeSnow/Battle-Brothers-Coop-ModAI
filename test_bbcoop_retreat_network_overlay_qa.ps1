[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
# Disposable QA only. Needs the normal campaign ownership overlay and the
# retreat-capable Release bridge. Copy the authored admission and exit modules
# into this disposable role before applying. Do not copy this scene into Setup.
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if((Split-Path -Leaf $root) -cne 'mod' -or
   (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa'){
    throw 'Only an isolated role-qa mod may receive this fixture'
}
$scene=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$state=Join-Path $root 'scripts\states\tactical_state.nut'
$layout=[IO.File]::ReadAllText($scene)
$pivot='this.Tactical.getTileSquare(x,y).removeObject();'
$initiative='side == 0 ? 235 : 165'
foreach($key in $pivot,$initiative){
    if([regex]::Matches($layout,[regex]::Escape($key)).Count -ne 1){
        throw 'Expected retreat placement seam was not found'
    }
}
$layout=$layout.Replace($pivot,"if (side == 1 && i == 0) { x = 1; y = 2; }`n                "+$pivot)
$layout=$layout.Replace($initiative,'side == 1 ? 235 : 205')
$code=[IO.File]::ReadAllText($state).Replace("`r`n","`n")
$old='			this.coopQACampaignTacticalProof();'
$audit=@'
			this.coopQACampaignTacticalProof();
			// Acknowledgements are consumed when the game pumps the session.
			root.coopNativeWorldSnapshot();
			if ("RetreatNativeProbed" in p)
			{
				if (!("RetreatNextActorProved" in p))
				{
					local next = this.Tactical.TurnSequenceBar.getActiveEntity();
					if (next != null)
					{
						local gate = root.CoopTacticalOwnership;
						local owner = gate.ownerOf(next.getID());
						if (next.getID() == p.RetreatNativeProbed || !next.isAlive() || !next.isPlacedOnMap() ||
							gate.m.AdvancePermitEpoch != null || owner != "party_A" || !gate.recordHostTurn(next,"2"))
							throw "BB_QA_RETREAT_NEXT_TURN_NOT_BOUND";
						p.RetreatNextActorProved <- true;
						this.logInfo("COOP_QA_RETREAT_NEXT_TURN role=" + p.Role + " owner=" + owner);
					}
				}
				this.Tactical.update();
				return;
			}
			if (p.Role == "party_A" && !("RetreatInbox" in p) && root.coopNativeArmRetreatInbox() == "READY")
				p.RetreatInbox <- true;
			if ("OpeningOK" in p && p.OpeningOK)
			{
				local gate = root.CoopTacticalOwnership;
				local actor = this.Tactical.TurnSequenceBar.getActiveEntity();
				local rows = this.m.Scenario.getQARows();
				local enemy = this.m.Scenario.getQAEnemy();
				local policy = this.new("scripts/coop_retreat_admission");
				if (actor == null || enemy == null || gate.ownerOf(actor.getID()) != "party_B" || !actor.isPlacedOnMap())
					throw "BB_QA_RETREAT_NATIVE_ACTOR_FIXTURE";
				local q = { Gate=gate, Battle=p.Battle, Active=actor, Actor=actor, Sender="party_B",
					Epoch=gate.m.LastEpoch, Slot=1, RosterRows=rows, Size=this.Tactical.getMapSize(),
					Arena=false, FleeProhibited=false, MovePending=false };
				local exitTile = this.Tactical.getTileSquare(0,2);
				local nav = this.Tactical.getNavigator();
				if (!("RetreatNativeMove" in p))
				{
					if (policy.check(q).Why != "not-on-edge" || exitTile == null)
						throw "BB_QA_RETREAT_NATIVE_START";
					exitTile.removeObject();
					local from = actor.getTile();
					local adjacent = false;
					for (local k=0; k<6; ++k)
						if (from.hasNextTile(k) && from.getNextTile(k).ID == exitTile.ID) adjacent = true;
					if (!adjacent || !exitTile.IsEmpty || exitTile.Type == this.Const.Tactical.TerrainType.Impassable)
						throw "BB_QA_RETREAT_NATIVE_NO_EDGE_ROUTE";
					local settings = nav.createSettings();
					settings.ActionPointCosts = actor.getActionPointCosts();
					settings.FatigueCosts = actor.getFatigueCosts();
					settings.FatigueCostFactor = this.Const.Movement.FatigueCostFactor;
					settings.ActionPointCostPerLevel = actor.getLevelActionPointCost();
					settings.FatigueCostPerLevel = actor.getLevelFatigueCost();
					settings.ZoneOfControlCost = 0;
					settings.AlliedFactions = actor.getAlliedFactions();
					settings.Faction = actor.getFaction();
					settings.AllowZoneOfControlPassing = true;
					settings.IsPlayer = true;
					if (!nav.findPath(from, exitTile, settings, 0)) throw "BB_QA_RETREAT_NATIVE_NO_PATH";
					local ap = actor.getActionPoints(), fat = actor.getFatigue();
					local cost = nav.getCostForPath(actor, settings, ap, actor.getFatigueMax() - fat);
					if (cost.Tiles != 1 || cost.IsMissingActionPoints || cost.IsMissingFatigue)
						throw "BB_QA_RETREAT_NATIVE_TOO_EXPENSIVE";
					p.RetreatNativeMove <- { AP=ap, Fat=fat, At=this.Time.getRealTimeF() };
				}
				local move = p.RetreatNativeMove;
				if (!("Done" in move))
				{
					if (this.Time.getRealTimeF() - move.At > 8.0) throw "BB_QA_RETREAT_NATIVE_TRAVEL_TIMEOUT";
					actor.onUpdate();
					if (nav.travel(actor, actor.getActionPoints(), actor.getFatigueMax() - actor.getFatigue()))
					{
						this.Tactical.update();
						return;
					}
					if (actor.getTile().ID != exitTile.ID || actor.getActionPoints() >= move.AP ||
						actor.getFatigue() <= move.Fat) throw "BB_QA_RETREAT_NATIVE_DID_NOT_MOVE";
					move.Done <- true;
					p.RetreatHandshake <- { Started=this.Time.getRealTimeF(), Sent=false, Seen=false, Revision=null };
					this.logInfo("COOP_QA_RETREAT_NATIVE_EDGE_STEP role=" + p.Role + " ap=" + move.AP + ":" + actor.getActionPoints());
				}
				local allow = policy.check(q);
				if (allow.Why != "admitted" || allow.Receipt.find(";x=0;y=2;edge=west") == null)
					throw "BB_QA_RETREAT_NATIVE_EDGE";
				local exchange = p.RetreatHandshake;
				if (this.Time.getRealTimeF() - exchange.Started > 15.0) throw "BB_QA_RETREAT_EXCHANGE_TIMEOUT";
				local seed = root.coopNativeSessionSeed();
				local request = "TA1;seed=" + seed + ";battle=" + p.Battle +
					";epoch=" + q.Epoch + ";company=party_B;slot=1;nonce=101;kind=retreat-edge;x=0;y=2;edge=west";
				local commit = "NPSB1;rev=0;TACTICAL_RETREAT_COMMIT1;seed=" + seed + ";" + allow.Receipt;
				if (p.Role == "party_B")
				{
					if (!exchange.Sent)
					{
						if (root.coopNativePublishGuestTactical(request) == "QUEUED") exchange.Sent = true;
						return;
					}
					local received = root.coopNativeNextNpcEntityStream();
					if (received == "UNAVAILABLE") return;
					if (received != commit) throw "BB_QA_RETREAT_COMMIT_MISMATCH";
				}
				else
				{
					if (!exchange.Seen)
					{
						local received = root.coopNativeTakeGuestRetreat();
						if (received == "UNAVAILABLE") return;
						if (received != request) throw "BB_QA_RETREAT_REQUEST_MISMATCH";
						exchange.Seen = true;
					}
					if (exchange.Revision == null)
					{
						local reply = root.coopNativePublishNpcEntityStream(commit);
						if (reply.slice(0,7) == "QUEUED:")
						{
							exchange.Revision = reply.slice(7);
							this.logInfo("COOP_QA_RETREAT_COMMIT_QUEUED role=party_A rev=" + exchange.Revision);
						}
						return;
					}
					local ack = root.coopNativeNpcEntityStreamAckedRevision();
					if (!("AckSeen" in exchange) || exchange.AckSeen != ack)
					{
						exchange.AckSeen <- ack;
						this.logInfo("COOP_QA_RETREAT_COMMIT_ACK_OBSERVED role=party_A rev=" + ack);
					}
					if (ack != exchange.Revision) return;
				}
				this.logInfo("COOP_QA_RETREAT_NETWORK_COMMIT role=" + p.Role);
				local keep = [];
				foreach(row in rows)
				{
					if (row.Actor.getID() == actor.getID()) continue;
					if (!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) throw "BB_QA_RETREAT_NATIVE_ALLY_FIXTURE";
					keep.push({ Actor=row.Actor, Tile=row.Actor.getTile().ID, Health=row.Actor.getHitpoints() });
				}
				local hp = actor.getHitpoints();
				local roster = this.Tactical.getRetreatRoster();
				local before = roster.getSize();
				local lastCombatResult = this.Tactical.Entities.m.LastCombatResult;
				// QA only: isolate the native removal and store the survivor. Do not call player.retreat(),
				// which unconditionally sets the combat result for the entire local battle.
				local exit = this.new("scripts/coop_retreat_exit");
				if (exit.applyVerified(q, allow.Receipt + ";extra=1", this.Tactical) != "receipt-mismatch" ||
					!actor.isPlacedOnMap() || roster.getSize() != before)
					throw "BB_QA_RETREAT_INVALID_COMMIT_APPLIED";
				if (exit.applyVerified(q, allow.Receipt, this.Tactical) != "exited" ||
					exit.applyVerified(q, allow.Receipt, this.Tactical) == "exited")
					throw "BB_QA_RETREAT_APPLY_IDEMPOTENCE";
				local kept = 0;
				foreach(saved in roster.getAll())
					if (saved.getID() == actor.getID()) ++kept;
				if (kept != 1 || this.Tactical.Entities.m.LastCombatResult != lastCombatResult || actor.isPlacedOnMap() || !actor.isAlive() || actor.getHitpoints() != hp ||
					roster.getSize() != before+1 || this.Tactical.Entities.isCombatFinished() ||
					root.coopNativeWorldPhase() != "BATTLE" || !enemy.isAlive() || !enemy.isPlacedOnMap())
					throw "BB_QA_RETREAT_NATIVE_REMOVAL";
				foreach(w in keep)
					if (!w.Actor.isAlive() || !w.Actor.isPlacedOnMap() ||
						w.Actor.getTile().ID != w.Tile || w.Actor.getHitpoints() != w.Health)
						throw "BB_QA_RETREAT_NATIVE_OTHER_CHANGED";
				p.RetreatNativeProbed <- actor.getID();
				this.logInfo("COOP_QA_RETREAT_NATIVE_REMOVAL_PASS role=" + p.Role + " " + allow.Receipt);
				return;
			}
'@

if([regex]::Matches($code,[regex]::Escape($old)).Count -ne 1){
    throw 'Expected retreat engine seam was not found'
}
[IO.File]::WriteAllText($scene,$layout)
[IO.File]::WriteAllText($state,$code.Replace($old,$audit))
