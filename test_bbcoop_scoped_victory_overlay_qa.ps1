[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the scoped outcome fixture.'
}
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$w=[IO.File]::ReadAllText($wf).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
$c=[IO.File]::ReadAllText($cf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Scoped victory fixture seam missing'}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'side == 0 ? (i == 0 ? 9 : 11)' 'side == 0 ? (i == 0 ? 11 : 11)'
# Only the fixture scene gets a deterministic, already-adjacent last enemy.
$c=Replace-One $c 'enemy.setHitpoints(50);' 'enemy.setHitpoints(1);'
$a='		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false };'
$b=@'
		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false,
			Money=this.World.Assets.getMoney(), Source=src };
'@
$w=Replace-One $w $a $b
$a="	function onReturnedFromTactical()`n	{`n		local root = this.getroottable();"
$b=@'
	function onReturnedFromTactical()
	{
		local root = this.getroottable();
		if ("CoopScopedNative" in root)
		{
			local state=root.CoopScopedNative;
			if ("Returned" in state) return;
			local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
			if (!("Left" in state) || !("Victory" in state) || view == null || view.A.Id != "0" || view.B.Id != "0" ||
				this.World.Assets.getMoney() != state.Money) throw "SCOPED_END_QA_WORLD_SETTLEMENT";
			local native=state.Role == "party_A" ? state.Source.NPC : state.Source.Marker;
			if (native == null || !native.isAlive() ||
				(state.Role == "party_A" && ""+native.getID() != state.Opponent))
				throw "SCOPED_END_QA_WORLD_OPPONENT_MISMATCH";
			native.die();
			if (native.isAlive()) throw "SCOPED_END_QA_ENEMY_REMAINED";
			state.Returned <- true;
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime = 0;
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
			if (!this.isVisible()) throw "SCOPED_END_QA_WORLD_HIDDEN";
			this.logInfo("COOP_SCOPED_END_QA_WORLD role="+state.Role+" payout=0 "+state.Victory);
			return;
		}
'@
$w=Replace-One $w $a $b
$a="			this.setInputLocked(true); // Engine witness, never a user session."
$b=@'
			if (state.Noted)
			{
				root.coopNativeWorldSnapshot();
				local enemy=this.m.Scenario.getQAEnemy();
				local gate=root.CoopTacticalOwnership;
				local seed=root.coopNativeSessionSeed();
				if (!("VictoryArm" in state))
				{
					if (state.Role == "party_A" && root.coopNativeArmScopedVictoryInbox() != "READY")
						throw "SCOPED_END_QA_NATIVE_INBOX";
					state.VictoryArm <- true;
				}
				if ("Victory" in state)
				{
					if (state.Role == "party_B" && !("GuestSubmitted" in state))
					{
						if (root.coopNativeConfirmScopedVictory(state.Victory) != "REJECT" ||
							root.coopNativePublishScopedVictory(state.Victory) != "QUEUED")
							throw "SCOPED_END_QA_GUEST_REPORT";
						state.GuestSubmitted <- true;
					}
					if (state.Role == "party_A" && !("Verified" in state))
					{
						local got=root.coopNativeTakeGuestScopedVictory();
						if (got != "UNAVAILABLE")
						{
							if (got != state.Victory ||
								root.coopNativeConfirmScopedVictory(state.Victory+"0") != "REJECT" ||
								root.coopNativeConfirmScopedVictory(state.Victory) != "ACK" ||
								root.coopNativeConfirmScopedVictory(state.Victory) != "REJECT")
								throw "SCOPED_END_QA_LOCAL_RESULT_CHECK";
							state.Verified <- true;
							this.logInfo("COOP_SCOPED_END_QA_CONFIRMED scope="+state.Encounter);
						}
					}
					local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
					if (!("Left" in state) && view != null && view.A.Id == "0" && view.B.Id == "0")
					{
						state.Left <- true;
						this.exitTactical();
					}
				}
				else if (enemy != null && !enemy.isAlive())
				{
					this.Tactical.Entities.checkCombatFinished(true);
					if (!this.m.IsBattleEnded && this.Tactical.Entities.getCombatResult() == this.Const.Tactical.CombatResult.EnemyDestroyed)
						this.onBattleEnded();
				}
				else if (actor != null && enemy != null && !("StrikeApplied" in state))
				{
					local attack="NPSB1;rev=0;COOP_SCOPED_STRIKE1;seed="+seed+
						";id="+state.Encounter+";opponent="+state.Opponent+";epoch=1;actor=party_A:1";
					local apply=false;
					if (state.Role == "party_A")
					{
						if (!("StrikeRevision" in state))
						{
							local submitted=root.coopNativePublishNpcEntityStream(attack);
							if (submitted.slice(0,7) == "QUEUED:") state.StrikeRevision <- submitted.slice(7);
						}
						else apply=root.coopNativeNpcEntityStreamAckedRevision() == state.StrikeRevision;
					}
					else
					{
						local got=root.coopNativeNextNpcEntityStream();
						if (got != "UNAVAILABLE" && got != attack) throw "SCOPED_END_QA_FOREIGN_ATTACK";
						apply=got == attack;
					}
					if (apply)
					{
						local allowed=state.Role == "party_A" ? gate.canLocalOrder(actor,actor,"1") : gate.canRemoteOrder(actor,actor,"1");
						local skill=actor.getSkills().getSkillByID("actives.thrust");
						if (!allowed || skill == null || !skill.isUsable() || !skill.onVerifyTarget(actor.getTile(),enemy.getTile()))
							throw "SCOPED_END_QA_INVALID_STRIKE";
						state.StrikeApplied <- true;
						this.Math.seedRandomString("BBATTACKQA3");
						skill.use(enemy.getTile());
					}
				}
			}
			this.setInputLocked(true); // Engine witness, never a user session.
'@
$t=Replace-One $t $a $b
$a=@'
		local root = this.getroottable();
		if (this.m.Scenario != null && "CoopQACampaignEncounter" in root)
		{
			local p = root.CoopQACampaignEncounter;
			local fighters = 0;
'@
$b=@'
		local root = this.getroottable();
		if (this.m.Scenario != null && "CoopScopedNative" in root)
		{
			local state=root.CoopScopedNative, enemy=this.m.Scenario.getQAEnemy();
			if ("Victory" in state) return;
			if (!isVictory || !("StrikeApplied" in state) || enemy == null || enemy.isAlive())
				throw "SCOPED_END_QA_NATIVE_VICTORY";
			local digest=0;
			foreach(row in this.m.Scenario.getQARows())
			{
				if (!row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) throw "SCOPED_END_QA_ROSTER_WITNESS";
				digest=(digest*31+(row.Company == "party_A" ? 1 : 2)*13+row.Slot*5+row.Actor.getHitpoints())%65521;
			}
			state.Victory <- "WV1;seed="+root.coopNativeSessionSeed()+";id="+state.Encounter+
				";opponent="+state.Opponent+";epoch=1;digest="+digest+";nonce=91";
			this.logInfo("COOP_SCOPED_END_QA_VICTORY role="+state.Role+" "+state.Victory);
			return;
		}
		if (this.m.Scenario != null && "CoopQACampaignEncounter" in root)
		{
			local p = root.CoopQACampaignEncounter;
			local fighters = 0;
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
