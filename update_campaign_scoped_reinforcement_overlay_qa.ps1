[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-One([string]$Text,[string]$Anchor,[string]$Replacement) {
    if ([regex]::Matches($Text,[regex]::Escape($Anchor)).Count -ne 1) { throw 'Reinforcement fixture anchor missing or ambiguous' }
    $Text.Replace($Anchor,$Replacement)
}
$scriptRoot=Join-Path $Mod 'scripts'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_reinforcement_deployment.nut') -Destination (Join-Path $scriptRoot 'coop_reinforcement_deployment.nut')
$world=Join-Path $scriptRoot 'states\world_state.nut'
$tactical=Join-Path $scriptRoot 'states\tactical_state.nut'
$scenario=Join-Path $scriptRoot 'scenarios\tactical\coop_scoped_battle_fixture.nut'
$w=[IO.File]::ReadAllText($world).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tactical).Replace("`r`n","`n")
$s=[IO.File]::ReadAllText($scenario).Replace("`r`n","`n")
$a=@'
					if (root.coopNativeScopedLoopbackFixture("beginA") != "ACK" ||
						root.coopNativeScopedLoopbackFixture("beginB") != "ACK")
'@
$b=@'
					if (root.coopNativeArmWorldEncounterInbox() != "READY" ||
						root.coopNativeScopedLoopbackFixture("beginA") != "ACK")
'@
$w=Replace-One $w $a $b
$a='				if (wire.find(";A=4101,5101,0,0,A;B=4102,5102,0,0,B") == null) return;'
$b=@'
				local leadOnly = wire.find(";A=4101,5101,0,0,A;B=0,0,0,0,A") != null;
				local reinforced = wire.find(";A=4101,5101,0,0,A;B=4101,5101,2,4,A") != null;

				if (s.Role == "party_B" && leadOnly && !("ReinforcementIntentSent" in s))
				{
					// The isolated 5101 opponent is a fixture ID. Use the real
					// authenticated guest position and current encounter revision.
					local codec=this.new("scripts/coop_encounter_snapshot"), view=codec.decode(wire);
					local world=codec.pieces(root.coopNativeWorldSnapshot(),59);
					if (!this.isVisible() || world.len() != 6 || world[4].find("B=") != 0 || view == null)
						return;
					local player=this.getPlayer(), tile=player == null ? null : player.getTile();
					if (tile == null) return;
					local xy=tile.Coords, arrival=""+xy.X+","+xy.Y;
					if (world[4] != "B="+arrival)
					{
						root.coopNativePublishPosition(arrival);
						return;
					}
					local request="WQ1;seed="+root.coopNativeSessionSeed()+";rev="+view.Revision+
						";opponent=5101;x="+xy.X+";y="+xy.Y+";join=4101;nonce=1";
					if (root.coopNativePublishWorldEncounter(request) != "QUEUED") return;
					s.ReinforcementIntentSent <- true;
					this.logInfo("COOP_REINFORCE_QA_WORLD_INTENT role=party_B");
				}
				if (!reinforced && (s.Role == "party_B" || !leadOnly)) return;
				if (s.Role == "party_B" && !("ReinforcementIntentSent" in s))
					throw "REINFORCE_QA_GUEST_WITHOUT_INTENT";
'@
$w=Replace-One $w $a $b
$s=Replace-One $s '        local guest = this.m.Role == "party_B";' '        local guest = false; // Both peers reproduce the same opening scene.'
$a='        this.m.Fighter = fighter;'
$b=@'
        local center = (h / 2).tointeger();
        this.Tactical.getTileSquare(0,center).removeObject();
        local blocker = this.Tactical.spawnEntity(script,0,center);
        blocker.setFaction(this.Const.Faction.Bandits);
        blocker.getBaseProperties().Initiative = 1;
        this.m.Fighter = fighter;
'@
$s=Replace-One $s $a $b
$a='		if (this.m.Scenario != null && "CoopScopedScene" in root)'
$b='		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;'
$i=$t.IndexOf($a,[StringComparison]::Ordinal)
$j=$t.IndexOf($b,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Reinforcement tactical update seam missing'}
$replacement=@'
		if (this.m.Scenario != null && "CoopScopedScene" in root)
		{
			local trial = root.CoopScopedScene, fixture = this.m.Scenario;
			local actor = fixture.m.Fighter, foe = fixture.m.Opponent;
			local wire = root.coopNativeEncounterSnapshot();
			local turns = this.Tactical.TurnSequenceBar;
			local active = turns.getActiveEntity();
			if (actor == null || foe == null || active != actor || trial.Left)
			{
				this.Tactical.update();
				return;
			}
			if (this.World.State.isVisible() || !actor.isPlacedOnMap() || !foe.isPlacedOnMap() ||
				!actor.isAlive() || !foe.isAlive()) throw "REINFORCE_QA_UNSAFE_NATIVE_SCENE";
			if (trial.Role == "party_A" && !trial.Sent)
			{
				if (wire.find(";A=4101,5101,0,0,A;B=0,0,0,0,A") == null ||
					this.Tactical.getNavigator().isTravelling(actor)) throw "REINFORCE_QA_START_NOT_VERIFIED";
				if (!trial.Proved)
				{
					trial.Proved=true;
					this.logInfo("COOP_REINFORCE_QA_ACTIVE encounter=4101 nextOwner=party_A");
				}
				local request=root.coopNativeTakeGuestWorldEncounter();
				if (request == "UNAVAILABLE") return;
				local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(request,59);
				local world=codec.pieces(root.coopNativeWorldSnapshot(),59);
				if (f.len() != 8 || f[3] != "opponent=5101" || f[6] != "join=4101" || world.len() != 6 ||
					world[4] != "B="+f[4].slice(2)+","+f[5].slice(2))
					throw "REINFORCE_QA_AUTHENTICATED_SCOPE";
				if (root.coopNativeDecideGuestWorldEncounter("reinforce-west|"+request) != "REINFORCED:4101" ||
					root.coopNativeDecideGuestWorldEncounter("reinforce-west|"+request) != "REJECT")
					throw "REINFORCE_QA_ADMISSION";
				trial.Sent = true;
				this.logInfo("COOP_REINFORCE_QA_HOST_VERIFIED encounter=4101");
				return;
			}
			if (wire.find(";A=4101,5101,0,0,A;B=4101,5101,2,4,A") == null) return;
			if (trial.Role == "party_B" && root.coopNativeDecideGuestWorldEncounter("reinforce-west|invalid") != "REJECT")
				throw "REINFORCE_QA_GUEST_ADMITTED";
			local core = this.new("scripts/coop_reinforcement_deployment");
			local q = { Assignment="4101", ActiveEncounter="4101", Epoch="1", Company="party_B",
				Edge=4, Slots=[4,1], SafeBoundary=true, Arena=false, Completed=false, AlreadyPresent=false };
			local layout = core.plan(q,this.Tactical,this.Const);
			if (layout == null || layout.Placements.len() != 2 ||
				layout.Placements[0].Slot != 1 || layout.Placements[1].Slot != 4)
				throw "REINFORCE_QA_LAYOUT";
			local probe = clone q;
			probe.SafeBoundary = false;
			if (core.plan(probe,this.Tactical,this.Const) != null) throw "REINFORCE_QA_ACTIVE_MOVE";
			probe.SafeBoundary = true; probe.Arena = true;
			if (core.plan(probe,this.Tactical,this.Const) != null) throw "REINFORCE_QA_ARENA_BYPASS";
			probe.Arena = false; probe.Assignment = "4102";
			if (core.plan(probe,this.Tactical,this.Const) != null) throw "REINFORCE_QA_OTHER_BATTLE";
			probe.Assignment = "4101"; probe.Slots = [1,1];
			if (core.plan(probe,this.Tactical,this.Const) != null) throw "REINFORCE_QA_REPEAT_SLOT";
			if (core.resolveVerified(q,layout.Receipt + ";extra=1",this.Tactical,this.Const) != null ||
				core.resolveVerified(q,layout.Receipt,this.Tactical,this.Const) == null) throw "REINFORCE_QA_RECEIPT";
			local initial = { aTile=actor.getTile().ID, eTile=foe.getTile().ID,
				aHp=actor.getHitpoints(), eHp=foe.getHitpoints(), current=active.getID() };
			local center = (this.Tactical.getMapSize().Y / 2).tointeger();
			foreach (row in layout.Placements)
			{
				if (row.X != 0 || row.Y == center) throw "REINFORCE_QA_EDGE_OR_OCCUPIED";
				local unit = this.Tactical.spawnEntity("scripts/entity/tactical/player",row.X,row.Y-row.X/2);
				unit.setFaction(this.Const.Faction.Player);
				unit.setScenarioValues();
				unit.setName("Reinforcement " + row.Slot);
				unit.getItems().equip(this.new("scripts/items/weapons/boar_spear"));
				unit.getSkills().update();
				if (turns.findEntityByID(turns.m.AllEntities,unit.getID()) == null) turns.addEntity(unit);
				if (!unit.isPlacedOnMap() || unit.getTile().ID != row.Tile ||
					turns.findEntityByID(turns.m.AllEntities,unit.getID()) == null)
					throw "REINFORCE_QA_NATIVE_REGISTRATION";
			}
			q.AlreadyPresent = true;
			if (core.resolveVerified(q,layout.Receipt,this.Tactical,this.Const) != null ||
				actor.getTile().ID != initial.aTile || actor.getHitpoints() != initial.aHp ||
				foe.getTile().ID != initial.eTile || foe.getHitpoints() != initial.eHp ||
				turns.getActiveEntity().getID() != initial.current || this.Tactical.Entities.isCombatFinished())
				throw "REINFORCE_QA_EXISTING_STATE_CHANGED";
			trial.Left = true;
			this.logInfo("COOP_REINFORCE_QA_DEPLOYED role=" + trial.Role + " " + layout.Receipt);
			this.Tactical.update();
			return;
		}
'@
$t=$t.Substring(0,$i)+$replacement+"`n"+$t.Substring($j)
[IO.File]::WriteAllText($world,$w)
[IO.File]::WriteAllText($tactical,$t)
[IO.File]::WriteAllText($scenario,$s)
