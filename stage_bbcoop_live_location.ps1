[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$record=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$marker=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'scoped-v9-live.marker')
if($marker.PSIsContainer -or ($marker.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
   [IO.File]::ReadAllText($marker.FullName).Trim() -cne 'BB-COOP-SCOPED-V9-LIVE-MENUS-1' -or
   !$record.PSIsContainer -or $record.Name -cne 'mod' -or
   $record.Parent.Parent.FullName -cne (Join-Path $layout.Build 'role-qa') -or
   $record.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$'){
    throw 'Only the generated role in the verified v9 installation may stage locations.'
}
foreach($entry in @($record,(Get-Item -LiteralPath (Join-Path $record.FullName 'scripts\states\world_state.nut')),
    (Get-Item -LiteralPath (Join-Path $record.FullName 'scripts\states\tactical_state.nut')))){
    for($i=$entry;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected authored location path.'}
    }
}
$r=$record.FullName
& (Join-Path $PSScriptRoot 'stage_bbcoop_live_location_world.ps1') $r
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_location_tactical_map.nut') -Destination (Join-Path $r 'scripts\coop_location_tactical_map.nut')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_location_loot.nut') -Destination (Join-Path $r 'scripts\coop_location_loot.nut')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_scoped_victory_flow.nut') -Destination (Join-Path $r 'scripts\coop_scoped_victory_flow.nut') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\scenarios\tactical\coop_location_siege_scene.nut') -Destination (Join-Path $r 'scripts\scenarios\tactical\coop_location_siege_scene.nut')
function Patch-Exact([string]$s,[string]$a,[string]$b) {
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Location runtime seam: $a"}
    $s.Replace($a,$b)
}
$wf=Join-Path $r 'scripts\states\world_state.nut'
$tf=Join-Path $r 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$a='		local rootCold = this.getroottable();'
$b=@"
		local rootCold = this.getroottable();
		if (!this.isVisible() && "CoopScopedNative" in rootCold &&
			rootCold.CoopScopedNative != null && "LocationResult" in rootCold.CoopScopedNative &&
			!("Returned" in rootCold.CoopScopedNative)) return;
"@
$w=Patch-Exact $w $a $b
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$a=@'
		this.coopLocationPilotTick(rootCold);
'@
$b=@'
		// This adapter is staged only in explicit isolated role runs.
		if (!("CoopLocationPilotLaunch" in rootCold))
		{
			rootCold.CoopLocationPilotLaunch <- this.coopLaunchLocationCombat.bindenv(this);
			rootCold.CoopLocationPilotSettlement <- true;
		}
		this.coopLocationPilotTick(rootCold);
		if (!this.isVisible() && "CoopScopedNative" in rootCold &&
			"LocationResult" in rootCold.CoopScopedNative && !("Returned" in rootCold.CoopScopedNative)) return;
'@
$w=Patch-Exact $w $a $b
$a=@'
	function coopLocationPilotLobby(_root)
'@
$b=@'
	function coopLaunchLocationCombat(_world,_event,_retire,_role,_seed)
	{
		local root=this.getroottable(), previous=root.CoopScopedNative;
		if (previous == null || !("Returned" in previous) ||
			previous.Checkpoint == null || !previous.Checkpoint.Done ||
			_event == null || _event.Plan == null || _retire == null)
			throw "LOCATION_PILOT_WORLD_NOT_READY";
		local scene=this.new("scripts/scenarios/tactical/coop_location_siege_scene");
		if (!scene.configure(_event.Plan,_seed,_role,_event.A,_event.B,this.new("scripts/coop_departure_spawn_map")))
			throw "LOCATION_PILOT_SCENE_NOT_READY";
		if ("CoopTacticalOwnership" in root) delete root.CoopTacticalOwnership;
		root.CoopScopedNative={ Role=_role, Encounter=_event.Encounter,
			Opponent=_event.Plan.Opponent, Source={LootTotal=[0,0,0,0]},
			NativeLocationLoot=this.new("scripts/coop_location_loot"),
			LocationResult=_retire, CountA=_event.A.len(), CountB=_event.B.len(),
			Noted=false, Money=this.World.Assets.getMoney() };
		this.m.CombatStartTime=this.Time.getVirtualTimeF();
		this.Time.setVirtualTime(0);
		this.Stash.setLocked(true);
		local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
		layer.setScenario(scene);
		this.hide();
	}

	function coopLocationPilotLobby(_root)
'@
$w=Patch-Exact $w $a $b
$a=@'
			local opponent=state.Role == "party_A" ? state.Source.NPC : state.Source.Marker;
			if (!("Left" in state) || opponent == null || !opponent.isAlive() ||
				(state.Role == "party_A" && ""+opponent.getID() != state.Opponent))
				throw "scoped-preview-return-not-confirmed";
'@
$b=@'
			local raid="LocationResult" in state;
			local opponent=raid ? state.LocationResult.verifiedSiteForReturn(root,state.Flow) :
				(state.Role == "party_A" ? state.Source.NPC : state.Source.Marker);
			if (!("Left" in state) || opponent == null || !opponent.isAlive() ||
				(state.Role == "party_A" && ""+opponent.getID() != state.Opponent) ||
				(raid && !state.NativeLocationLoot.canStash(this.Stash)))
				throw "scoped-preview-return-not-confirmed";
'@
$w=Patch-Exact $w $a $b
$a=@'
			opponent.die();
			if (opponent.isAlive()) throw "scoped-preview-opponent-remained";
'@
$b=@'
			if (raid)
			{
				if (!state.LocationResult.retire(root,state.Flow) ||
					!state.NativeLocationLoot.writeOwnerItems(this.Stash)) throw "LOCATION_PILOT_SITE_NOT_SETTLED";
				this.logInfo("COOP_LOCATION_PILOT_VICTORY_COMMITTED role="+state.Role+" opponent="+state.Opponent);
				if ("CoopLocationPilotLobby" in root) root.CoopLocationPilotLobby.m.Ticket=null;
			}
			else
			{
				opponent.die();
				if (opponent.isAlive()) throw "scoped-preview-opponent-remained";
			}
'@
$w=Patch-Exact $w $a $b
$a=@'
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
'@
$b=@'
			if (raid) this.setAutoPause(false);
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
'@
$w=Patch-Exact $w $a $b
$a=@'
		this.coopLocationPilotTick(rootCold);
		if (!this.isVisible() && "CoopScopedNative" in rootCold &&
'@
$b=@'
		local lastRaid="CoopScopedNative" in rootCold ? rootCold.CoopScopedNative : null;
		if (lastRaid != null && "LocationResult" in lastRaid && lastRaid.Role == "party_A" &&
			"Returned" in lastRaid && "Checkpoint" in lastRaid && lastRaid.Checkpoint.Done &&
			!("StockReturnScheduled" in lastRaid))
		{
			// Like stock onCombatFinished: allow the native contract manager
			// to observe the retired destination, without paying or advancing it here.
			lastRaid.StockReturnScheduled <- true;
			lastRaid.StockReturnRetryAt <- this.Time.getRealTimeF()+1.0;
			this.m.IsTriggeringContractUpdatesOnce = true;
		}
		if (lastRaid != null && "StockReturnRetryAt" in lastRaid && this.isVisible() &&
			!this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() &&
			this.Time.getRealTimeF() >= lastRaid.StockReturnRetryAt)
		{
			local owner=this.World.Contracts.getActiveContract();
			local ticket=lastRaid.LocationResult.m.Ticket;
			if (owner != null && ticket.Contract != null && owner.getID() == ticket.Contract &&
				owner.getType() == "contract.drive_away_bandits" && owner.getActiveState() != null &&
				(owner.m.Destination == null || owner.m.Destination.isNull()))
			{
				local phase=owner.getActiveState().ID;
				if (phase == "Running" && !("StockRunningPoked" in lastRaid))
				{
					lastRaid.StockRunningPoked <- true;
					owner.update();
					local after=owner.getActiveState();
					this.logInfo("COOP_LOCATION_CONTRACT_TURNIN_ROUTE initial=Running after="+(after==null ? "-" : after.ID));
				}
				else if (phase == "Return" && !this.isPaused() && !("StockAtEmployerPoked" in lastRaid) &&
					owner.getHome() != null && !owner.getHome().isNull() && owner.isPlayerAt(owner.getHome()))
				{
					lastRaid.StockAtEmployerPoked <- true;
					owner.update();
				}
			}
		}
		this.coopLocationPilotTick(rootCold);
		if (!this.isVisible() && "CoopScopedNative" in rootCold &&
'@
$w=Patch-Exact $w $a $b

$a=@'
				if (numA != state.CountA || numB != state.CountB || !gate.recordHostTurn(actor,"1") ||
					gate.ownerOf(actor.getID()) != "party_A" ||
					gate.canLocalOrder(actor,actor,"1") != (state.Role == "party_A"))
'@
$b=@'
				local raid="LocationResult" in state;
				if (numA != state.CountA || numB != state.CountB || !gate.recordHostTurn(actor,"1") ||
					(!raid && (gate.ownerOf(actor.getID()) != "party_A" ||
						gate.canLocalOrder(actor,actor,"1") != (state.Role == "party_A"))))
'@
$t=Patch-Exact $t $a $b
$t=Patch-Exact $t 'local witness=this.m.Scenario.m.EnemyWitness;' 'local witness=raid ? this.m.Scenario.m.Enemies : this.m.Scenario.m.EnemyWitness;'
$t=Patch-Exact $t 'if (types.len() != 2 || tiles.len() != 3) throw "MIXED_ENEMY_QA_MISSING_VARIETY";' 'if ((!raid && (types.len() != 2 || tiles.len() != 3)) || (raid && (tiles.len() < 1 || tiles.len() > 24))) throw "MIXED_ENEMY_QA_MISSING_VARIETY";'
$a=@'
				if ("EnemyWitness" in this.m.Scenario.m)
				{
					enemies=[];
					foreach (i,row in this.m.Scenario.m.EnemyWitness)
'@
$b=@'
				local raid="LocationResult" in state;
				if (raid || "EnemyWitness" in this.m.Scenario.m)
				{
					enemies=[];
					foreach (i,row in (raid ? this.m.Scenario.m.Enemies : this.m.Scenario.m.EnemyWitness))
'@
$t=Patch-Exact $t $a $b
$t=Patch-Exact $t 'Enemies=enemies,AllowRetreat=true,AllowBoundedCrossbow=true,AllowKitActions=true' 'Enemies=enemies,AllowRetreat=!raid,AllowBoundedCrossbow=true,AllowKitActions=true,RecoverRaidAI=raid'
$a='				state.Enemies <- enemies;'
$b=@'
				// Use one ordered main-thread stock think() for the new scene.
				// A second scene can otherwise stall in the old background worker.
				if (raid && this.Const.AI.ParallelizationMode)
					this.Root.setBackgroundTaskCallback(null);
				state.Enemies <- enemies;
'@
$t=Patch-Exact $t $a $b
$a='Money=state.Money,Loot=state.Source.LootTotal}'
$b='Money=state.Money,Loot=state.Source.LootTotal,LocationLoot=raid}'
$t=Patch-Exact $t $a $b
$a=@'
					if (state.Flow.m.Result == null && (enemiesDefeated || routed) &&
						state.Driver.m.Channel.m.Flight == null)
'@
$b=@'
					local lootReady=true;
					if ("LocationResult" in state && state.Flow.m.Result == null &&
						(enemiesDefeated || routed) && state.Driver.m.Channel.m.Flight == null)
					{
						this.Tactical.Entities.checkCombatFinished(true);
						lootReady=state.NativeLocationLoot.tick(root,state,this.Stash);
					}
					if (lootReady && state.Flow.m.Result == null && (enemiesDefeated || routed) &&
						state.Driver.m.Channel.m.Flight == null)
'@
$t=Patch-Exact $t $a $b
$t=Patch-Exact $t 'if (!this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity())) this.cancelCurrentAction();' @"
			local selected=this.Tactical.TurnSequenceBar.getActiveEntity();
			if (!this.coopCanLocalInput(selected) &&
				(!("LocationResult" in state) || selected == null || selected.isPlayerControlled()))
				this.cancelCurrentAction();
"@
$a='					local lootReady=true;'
$b=@"
					local raidActor=this.Tactical.TurnSequenceBar.getActiveEntity();
					if ("LocationResult" in state && raidActor != null && !raidActor.isPlayerControlled())
					{
						local agent=raidActor.getAIAgent(), now=this.Time.getRealTimeF(), epoch=state.Driver.m.Ctx.Gate.m.LastEpoch;
						if (!("RaidAIAt" in state) || now >= state.RaidAIAt)
						{
							state.RaidAIAt <- now+2.0;
							this.logInfo("COOP_LOCATION_AI_RUN role="+state.Role+" epoch="+epoch+
								" pause="+this.m.IsGamePaused+" aiPause="+this.m.IsAIPaused+
								" camera="+this.Tactical.CameraDirector.isDelayed()+" travelling="+this.Tactical.getNavigator().IsTravelling+
								" eval="+(agent != null && agent.isEvaluating())+" turn="+(agent != null && agent.m.IsTurnStarted)+
								" ended="+this.isBattleEnded()+" evalStep="+(agent == null ? "-" : ""+agent.m.NextBehaviorToEvaluate)+
								" due="+(agent == null ? "-" : ""+agent.m.NextEvaluationTime)+" nativeMs="+this.Time.getVirtualTime()+
								" virtual="+this.Time.getVirtualTimeF());
						}
					}
					local lootReady=true;
"@
$t=Patch-Exact $t $a $b
$a=@'
	function updateCurrentEntity()
	{
'@
$b=@'
	function updateCurrentEntity()
	{
		local raidRoot=this.getroottable();
		local serialRaid="CoopScopedNative" in raidRoot && raidRoot.CoopScopedNative != null &&
			"LocationResult" in raidRoot.CoopScopedNative && !("Returned" in raidRoot.CoopScopedNative);
		local serialHostJournal="CoopScopedNative" in raidRoot && raidRoot.CoopScopedNative!=null &&
			"Driver" in raidRoot.CoopScopedNative && "HostActionJournalV1" in raidRoot.CoopScopedNative.Driver.m.Ctx &&
			raidRoot.CoopScopedNative.Driver.m.Ctx.HostActionJournalV1;
'@
$t=Patch-Exact $t $a $b
$a=@'
				if (!this.m.IsAIPaused)
				{
					local agent = activeEntity.getAIAgent();

					if (!this.Const.AI.ParallelizationMode || !agent.isEvaluating())
'@
$b=@'
				if (!this.m.IsAIPaused)
				{
					local agent = activeEntity.getAIAgent();

					if (serialRaid || serialHostJournal || !this.Const.AI.ParallelizationMode || !agent.isEvaluating())
'@
$t=Patch-Exact $t $a $b

[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
