[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the full driver payout fixture.'
}
foreach($leaf in @('coop_scoped_survivor_state.nut','coop_scoped_campaign_payout.nut','coop_tactical_gear_result.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
}
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Driver payout seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$a='		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false };'
$b=@'
		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false,
			Money=this.World.Assets.getMoney(), Source=src };
'@
$w=Replace-One $w $a $b
$a=@'
	function onReturnedFromTactical()
	{
		local root = this.getroottable();
'@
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
				this.World.Assets.getMoney() != state.Money)
				throw "DRIVER_PAYOUT_QA_WORLD_UNCONFIRMED";
			local opponent=state.Role == "party_A" ? state.Source.NPC : state.Source.Marker;
			if (opponent == null || !opponent.isAlive() ||
				(state.Role == "party_A" && ""+opponent.getID() != state.Opponent))
				throw "DRIVER_PAYOUT_QA_WRONG_OPPONENT";
			local survivor=this.new("scripts/coop_scoped_survivor_state");
			local result=survivor.prepareOwn(state.Survivors,state.Role,this.World.getPlayerRoster());
			if (result == null || !survivor.apply(result)) throw "DRIVER_PAYOUT_QA_LOCAL_ROSTER";
			local flags=this.World.Statistics.getFlags(), payout=this.new("scripts/coop_scoped_campaign_payout");
			local paid=payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags);
			if (paid == null)
			{
				survivor.rollback(result);
				throw "DRIVER_PAYOUT_QA_COULD_NOT_CREDIT";
			}
			if (payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags) != null ||
				flags.getAsInt(state.Credit.Key) != 1) throw "DRIVER_PAYOUT_QA_DUPLICATE_CREDIT";
			opponent.die();
			if (opponent.isAlive()) throw "DRIVER_PAYOUT_QA_ENEMY_REMAINED";
			state.Returned <- true;
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime = 0;
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
			if (!this.isVisible()) throw "DRIVER_PAYOUT_QA_WORLD_HIDDEN";
			local hostileMap=null;
			if (state.Role == "party_B" && "HostileMap" in state.Source)
			{
				hostileMap=state.Source.HostileMap;
				if (!hostileMap.noteConfirmedRetired(state.Opponent) ||
					hostileMap.get(state.Source.SideKey) == null || !hostileMap.detachBeforeSave())
					throw "DRIVER_PAYOUT_QA_MARKER_DETACH";
			}
			local saveName=state.Role == "party_A" ? "bbcoop_qa_scoped_result_A" : "bbcoop_qa_scoped_result_B";
			this.saveCampaign(saveName,saveName);
			if (hostileMap != null && (!hostileMap.restoreAfterSave(this.World) || hostileMap.get(state.Opponent) != null ||
				hostileMap.get(state.Source.SideKey) == null))
				throw "DRIVER_PAYOUT_QA_MARKER_RESTORE";
			local owned=survivor.witnessOwn(this.World.getPlayerRoster());
			if (owned == null) throw "DRIVER_PAYOUT_QA_SAVED_STATE";
			this.logInfo("COOP_DRIVER_PAYOUT_QA_STATE role="+state.Role+" "+owned);
			local loot=this.new("scripts/coop_campaign_loot_qa");
			this.logInfo("COOP_DRIVER_PAYOUT_QA_SURVIVORS role="+state.Role+" hpLoss="+result.HP.tointeger()+
				" armorLoss="+result.Armor.tointeger()+" roster="+result.Health.len());
			this.logInfo("COOP_SCOPED_PAYOUT_QA_WORLD role="+state.Role+" share="+loot.show(paid.Share)+
				" money="+paid.Before[0]+":"+paid.After[0]+" "+state.Victory);
			return;
		}
'@
$w=Replace-One $w $a $b
$a='			local controlsLive="ActionDriver" in state && state.ActionDriver.Driver.localInput(this.Tactical);'
$b=@'
			if (state.Noted && "ActionDriver" in state)
			{
				local runtime=state.ActionDriver, gate=root.CoopTacticalOwnership;
				if (!("VictoryArm" in state))
				{
					if (state.Role == "party_A" && root.coopNativeArmScopedVictoryInbox() != "READY")
						throw "DRIVER_PAYOUT_QA_NATIVE_INBOX";
					state.VictoryArm <- true;
				}
				if (runtime.Phase == 6 && !("Victory" in state))
				{
					local enemy=this.m.Scenario.getQAEnemy();
					this.Tactical.Entities.checkCombatFinished(true);
					if (enemy == null || enemy.isAlive() ||
						this.Tactical.Entities.getCombatResult() != this.Const.Tactical.CombatResult.EnemyDestroyed)
						throw "DRIVER_PAYOUT_QA_NATIVE_VICTORY";
					local survivor=this.new("scripts/coop_scoped_survivor_state");
					local proof=survivor.capture(this.m.Scenario.getQARows());
					if (proof == null || gate.m.LastEpoch != "4") throw "DRIVER_PAYOUT_QA_ROSTER_CAPTURE";
					state.Survivors <- proof;
					local seed=root.coopNativeSessionSeed();
					state.Victory <- "WV1;seed="+seed+";id="+state.Encounter+";opponent="+state.Opponent+
						";epoch="+gate.m.LastEpoch+";digest="+proof.Digest+";nonce=91";
					state.Payout <- { Role=state.Role,Seed=seed,Encounter=state.Encounter,Opponent=state.Opponent,
						Receipt=state.Victory,Total=state.Source.LootTotal };
					local flags=this.World.Statistics.getFlags(), payout=this.new("scripts/coop_scoped_campaign_payout");
					state.Credit <- payout.prepare(state.Payout,this.World.Assets,flags);
					local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
					if (state.Credit == null || view == null || view.A.Id != state.Encounter || view.B.Id != state.Encounter ||
						payout.apply(state.Payout,state.Credit,view,this.World.Assets,flags) != null ||
						this.World.Assets.getMoney() != state.Money)
						throw "DRIVER_PAYOUT_QA_TOO_EARLY";
					runtime.Driver.stop(root);
					this.logInfo("COOP_SCOPED_END_QA_VICTORY role="+state.Role+" "+state.Victory);
				}
				if ("Victory" in state)
				{
					if (state.Role == "party_B" && !("GuestSubmitted" in state))
					{
						if (root.coopNativeConfirmScopedVictory(state.Victory) != "REJECT" ||
							root.coopNativePublishScopedVictory(state.Victory) != "QUEUED")
							throw "DRIVER_PAYOUT_QA_GUEST_REPORT";
						state.GuestSubmitted <- true;
					}
					if (state.Role == "party_A" && !("Verified" in state))
					{
						local got=root.coopNativeTakeGuestScopedVictory();
						if (got != "UNAVAILABLE")
						{
							if (got != state.Victory || root.coopNativeConfirmScopedVictory(got+"0") != "REJECT" ||
								root.coopNativeConfirmScopedVictory(got) != "ACK" || root.coopNativeConfirmScopedVictory(got) != "REJECT")
								throw "DRIVER_PAYOUT_QA_PROOF_MISMATCH";
							state.Verified <- true;
						}
					}
					local current=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
					if (!("Left" in state) && current != null && current.A.Id == "0" && current.B.Id == "0")
					{
						state.Left <- true;
						this.exitTactical();
						return;
					}
				}
			}
			local controlsLive="ActionDriver" in state && state.ActionDriver.Driver.localInput(this.Tactical);
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
