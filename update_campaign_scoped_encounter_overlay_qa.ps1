[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
function Replace-One([string]$Text,[string]$Anchor,[string]$Replacement) {
    if ([regex]::Matches($Text,[regex]::Escape($Anchor)).Count -ne 1) {
        throw 'Scoped encounter fixture anchor missing or ambiguous'
    }
    $Text.Replace($Anchor,$Replacement)
}
$scriptRoot=Join-Path $Mod 'scripts'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_scoped_battle_fixture.nut') -Destination (Join-Path $scriptRoot 'scenarios\tactical\coop_scoped_battle_fixture.nut')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'coop_encounter_snapshot.nut') -Destination (Join-Path $scriptRoot 'coop_encounter_snapshot.nut')
$world=Join-Path $scriptRoot 'states\world_state.nut'
$tactical=Join-Path $scriptRoot 'states\tactical_state.nut'
$w=[IO.File]::ReadAllText($world).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tactical).Replace("`r`n","`n")
$anchor=@'
		if (s.Done)
		{
			this.coopQABootstrapReloadRoster(s);
'@
$replacement=@'
		if (s.Done)
		{
			if ("coopNativeScopedLoopbackFixture" in root)
			{
				if ("CoopScopedScene" in root) return;
				if (root.coopNativePeerLink() == "LOST") throw "SCOPED_QA_LINK_LOST";
				local wire = root.coopNativeEncounterSnapshot();
				if (s.Role == "party_A" && wire.find(";A=0,0,0,0,A;B=0,0,0,0,A") != null)
				{
					if (root.coopNativeScopedLoopbackFixture("beginA") != "ACK" ||
						root.coopNativeScopedLoopbackFixture("beginB") != "ACK")
						throw "SCOPED_QA_ADMISSION";
					wire = root.coopNativeEncounterSnapshot();
				}
				if (wire.find(";A=4101,5101,0,0,A;B=4102,5102,0,0,B") == null) return;
				local codec=this.new("scripts/coop_encounter_snapshot");
				local view=codec.decode(wire), entry=codec.forRole(view,s.Role);
				if (entry == null || entry.Id == "0" || entry.Opponent == "0" ||
					codec.decode("E1;s;A=4101,5101,0,0,A;B=0,0,0,0,A") != null ||
					codec.decode("E1;seq=18446744073709551616;A=4101,5101,0,0,A;B=0,0,0,0,A") != null ||
					codec.decode("E1;seq=9;A=4101,5101,0,0,A;B=4102,5101,0,0,B") != null ||
					codec.decode("E1;seq=9;A=4101,5101,0,0,A;B=4101,5101,2,0,A") != null ||
					codec.decode("E1;seq=9;A=4101,5101,0,0,A;B=4101,5101,1,0,B") != null ||
					codec.decode("E1;seq=9;A=4101,5101,0,0,A;B=0,0,0,0,A;extra=1") != null)
					throw "SCOPED_QA_DECODE";
				this.logInfo("COOP_E1_QA_DECODED role="+s.Role+" encounter="+entry.Id);
				root.CoopScopedScene <- { Role=s.Role, Proved=false, Sent=false, Swings=0, Left=false, Money=this.World.Assets.getMoney() };
				local scene = this.new("scripts/scenarios/tactical/coop_scoped_battle_fixture");
				scene.configure(s.Role);
				this.m.CombatStartTime = this.Time.getVirtualTimeF();
				this.Time.setVirtualTime(0);
				this.Stash.setLocked(true);
				local layer = this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
				layer.setScenario(scene);
				this.hide();
				if (this.isVisible()) throw "SCOPED_QA_OVERLAP";
				return;
			}
			this.coopQABootstrapReloadRoster(s);
'@
$w=Replace-One $w $anchor $replacement
$anchor="	function onReturnedFromTactical()`n	{`n		local root = this.getroottable();"
$replacement=@'
	function onReturnedFromTactical()
	{
		local root = this.getroottable();
		if ("CoopScopedScene" in root && root.CoopScopedScene.Role == "party_A")
		{
			local scene = root.CoopScopedScene;
			if (!scene.Left || this.World.Assets.getMoney() != scene.Money ||
				root.coopNativeEncounterSnapshot().find(";A=0,0,0,0,A;B=4102,5102,0,0,B") == null)
				throw "SCOPED_QA_RETURN_WITNESS";
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime = 0;
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
			if (!this.isVisible()) throw "SCOPED_QA_WORLD_NOT_VISIBLE";
			this.logInfo("COOP_SCOPED_QA_HOST_WORLD other=4102 opponent=5102");
			return;
		}
'@
$w=Replace-One $w $anchor $replacement
$anchor='		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;'
$replacement=@'
		if (this.m.Scenario != null && "CoopScopedScene" in root)
		{
			local trial = root.CoopScopedScene, fixture = this.m.Scenario;
			local actor = fixture.m.Fighter, foe = fixture.m.Opponent;
			local wire = root.coopNativeEncounterSnapshot();
			local proof = "QC1;seed=" + root.coopNativeSessionSeed() + ";rev=1;offer=4102;nonce=1";
			if (actor == null || foe == null || this.m.IsBattleEnded) { this.Tactical.update(); return; }
			if (!trial.Proved)
			{
				if (this.World.State.isVisible() || !actor.isPlacedOnMap() || !foe.isPlacedOnMap() ||
					!actor.isAlive() || !foe.isAlive()) throw "SCOPED_QA_NOT_IN_TACTICAL_LAYER";
				trial.Proved = true;
				this.logInfo("COOP_SCOPED_QA_LIVE role=" + trial.Role +
					" " + (trial.Role == "party_A" ? "encounter=4101 opponent=5101" : "encounter=4102 opponent=5102"));
			}
			if (trial.Role == "party_B")
			{
				if (!trial.Sent)
				{
					if (root.coopNativeScopedLoopbackFixture("endA") != "REJECT" ||
						root.coopNativePublishGuestTactical(proof) != "QUEUED")
						throw "SCOPED_QA_GUEST_WITNESS";
					trial.Sent = true;
				}
				if (!trial.Left && wire.find(";A=0,0,0,0,A;B=4102,5102,0,0,B") != null)
				{
					if (this.World.State.isVisible() || this.Tactical.Entities.isCombatFinished() ||
						!foe.isAlive() || !foe.isPlacedOnMap() || foe.getHitpoints() != 37)
						throw "SCOPED_QA_GUEST_CHANGED";
					trial.Left = true;
					this.logInfo("COOP_SCOPED_QA_GUEST_REMAINED encounter=4102 opponent=5102 hp=37");
				}
			}
			else
			{
				if (!trial.Sent)
				{
					local seen = root.coopNativeTakeGuestTactical();
					if (seen == proof) trial.Sent = true;
					else if (seen != "UNAVAILABLE") throw "SCOPED_QA_WRONG_GUEST_WITNESS";
				}
				if (trial.Sent && !foe.isAlive())
				{
					this.Tactical.Entities.checkCombatFinished(true);
					if (!this.m.IsBattleEnded && this.Tactical.Entities.getCombatResult() == this.Const.Tactical.CombatResult.EnemyDestroyed)
						this.onBattleEnded();
					return;
				}
				if (trial.Sent && this.Tactical.TurnSequenceBar.getActiveEntity() == actor &&
					foe.isAlive() && trial.Swings == 0)
				{
					local skill = actor.getSkills().getSkillByID("actives.thrust");
					if (skill == null || !skill.isUsable() || !skill.onVerifyTarget(actor.getTile(),foe.getTile()))
						throw "SCOPED_QA_ATTACK_TARGET";
					++trial.Swings;
					this.Math.seedRandomString("BBATTACKQA3");
					skill.use(foe.getTile());
				}
			}
			this.Tactical.update();
			return;
		}
		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;
'@
$t=Replace-One $t $anchor $replacement
$anchor="		if (this.m.Scenario != null && `"CoopQACampaignEncounter`" in root)`n		{`n			local p = root.CoopQACampaignEncounter;`n			local fighters = 0;"
$replacement=@'
		if (this.m.Scenario != null && "CoopScopedScene" in root)
		{
			local trial = root.CoopScopedScene;
			if (trial.Role != "party_A" || !trial.Sent || !isVictory || trial.Swings == 0 ||
				this.m.Scenario.m.Opponent.isAlive() || root.coopNativeScopedLoopbackFixture("endA") != "ACK")
				throw "SCOPED_QA_NATIVE_OUTCOME";
			trial.Left = true;
			this.logInfo("COOP_SCOPED_QA_NATIVE_VICTORY encounter=4101 opponent=5101");
			this.exitTactical();
			return;
		}
		if (this.m.Scenario != null && "CoopQACampaignEncounter" in root)
		{
			local p = root.CoopQACampaignEncounter;
			local fighters = 0;
'@
$t=Replace-One $t $anchor $replacement
[IO.File]::WriteAllText($world,$w)
[IO.File]::WriteAllText($tactical,$t)
