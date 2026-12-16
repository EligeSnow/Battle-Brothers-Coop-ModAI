[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the dynamic encounter fixture.'
}
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace("`r`n","`n")
$t=[IO.File]::ReadAllText($tf).Replace("`r`n","`n")
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw 'Dynamic encounter seam missing'}
    $Text.Replace($Old,$New)
}
$a='							source.WorldIntentSeen <- true;'
$b=@'
							source.WorldIntentWire <- wire;
							source.WorldIntentSeen <- true;
'@
$w=Replace-One $w $a $b
$a=@'
						if (_root.coopNativeWorldController("begin") != "ACK")
							throw "WORLD_INTENT_QA_HOST_APPLY";
'@
$b=@'
						local tail=source.WorldIntentWire.find(";nonce=77");
						if (tail == null || _root.coopNativeDecideGuestWorldEncounter("together|"+
							source.WorldIntentWire.slice(0,tail)+";nonce=78") != "REJECT")
							throw "DYNAMIC_QA_ALTERED_APPROVAL";
						local accept=_root.coopNativeDecideGuestWorldEncounter("together|"+source.WorldIntentWire);
						if (accept.slice(0,9) != "ADMITTED:" ||
							_root.coopNativeDecideGuestWorldEncounter("together|"+source.WorldIntentWire) != "REJECT" ||
							_root.coopNativeWorldPhase() != "WORLD") throw "DYNAMIC_QA_HOST_ADMIT";
						this.logInfo("COOP_DYNAMIC_QA_HOST_ADMITTED encounter="+accept.slice(9)+" opponent="+source.HostID);
'@
$w=Replace-One $w $a $b
$a='				this.coopQABootstrapEnterEncounter(root, s);'
$b='				this.coopQADynamicEntry(root, s);'
$w=Replace-One $w $a $b
$a='	function coopQABootstrapEnterEncounter( _root, _s )'
$b=@'
	function coopQADynamicEntry( _root, _s )
	{
		if (!("RosterReceived" in _s) || !_s.RosterReceived || "CoopScopedNative" in _root) return;
		local src=_s.WorldEncounterSource;
		local wire=_root.coopNativeEncounterSnapshot();
		local view=this.new("scripts/coop_encounter_snapshot").decode(wire);
		if (view == null || view.B.Id == "0") return; // wait for signed assignment
		if (view.A.Id != view.B.Id || view.A.Entry != 1 || view.B.Entry != 0 ||
			view.A.Authority != "party_B" || view.B.Authority != "party_B" ||
			view.A.Opponent != src.HostID || view.B.Opponent != src.HostID)
			throw "DYNAMIC_QA_SCOPE_MISMATCH";
		local roster=_s.RosterModel.parseReport(_s.RosterWire,_s.Role,_root.coopNativeSessionSeed());
		local peer=_s.RosterModel.getRemoteRoster();
		if (roster == null || peer == null) throw "DYNAMIC_QA_ROSTER";
		local a=_s.Role == "party_A" ? roster.brothers : peer.brothers;
		local b=_s.Role == "party_B" ? roster.brothers : peer.brothers;
		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false };
		local scene=this.new("scripts/scenarios/tactical/coop_campaign_battle_qa");
		scene.configure({ Role=_s.Role, A=a, B=b, MapTerrain=src.Terrain, EnemySourceID=src.HostID,
			EnemyScript="scripts/entity/tactical/enemies/bandit_thug" });
		this.m.CombatStartTime = this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
		if (this.isVisible()) throw "DYNAMIC_QA_OVERLAP";
	}

	function coopQABootstrapEnterEncounter( _root, _s )
'@
$w=Replace-One $w $a $b
$a='		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;'
$b=@'
		if (this.m.Scenario != null && "CoopScopedNative" in root)
		{
			local state=root.CoopScopedNative;
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
			if (!state.Noted && actor != null)
			{
				local view=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
				local rows=this.m.Scenario.getQARows(), enemy=this.m.Scenario.getQAEnemy();
				if (view == null || view.A.Id != state.Encounter || view.B.Id != state.Encounter ||
					view.A.Authority != "party_B" || view.B.Opponent != state.Opponent ||
					rows.len() != 7 || enemy == null || !enemy.isAlive() || !enemy.isPlacedOnMap() ||
					this.World.State.isVisible()) throw "DYNAMIC_QA_COMBAT_STATE";
				local gate=this.new("scripts/coop_tactical_ownership");
				if (!gate.configure(state.Role,state.Encounter)) throw "DYNAMIC_QA_OWNERSHIP_SCOPE";
				local numA=0,numB=0;
				foreach(row in rows)
				{
					if (!row.Actor.isPlacedOnMap() || !gate.bindActor(row.Actor,row.Company)) throw "DYNAMIC_QA_OWNERSHIP_ROSTER";
					if (row.Company == "party_A") ++numA; else ++numB;
				}
				if (numA != 3 || numB != 4 || !gate.recordHostTurn(actor,"1") ||
					gate.ownerOf(actor.getID()) != "party_A" ||
					gate.canLocalOrder(actor,actor,"1") != (state.Role == "party_A"))
					throw "DYNAMIC_QA_WRONG_LOCAL_TURN";
				root.CoopTacticalOwnership <- gate;
				state.Noted=true;
				this.logInfo("COOP_DYNAMIC_QA_READY role="+state.Role+
					" localControls="+(state.Role == "party_A" ? 1 : 0)+" DYN1;encounter="+state.Encounter+
					";opponent="+state.Opponent+";A=3;B=4;authority=B;turn=A");
			}
			this.setInputLocked(true); // Engine witness, never a user session.
			this.Tactical.update();
			return;
		}
		local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;
'@
$t=Replace-One $t $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
