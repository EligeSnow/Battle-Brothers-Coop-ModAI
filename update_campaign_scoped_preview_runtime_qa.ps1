[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
$roleDir=Split-Path -Parent $root
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent $roleDir)) -cne 'role-qa' -or
    (Split-Path -Leaf $roleDir) -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$') {
    throw 'The scoped preview can only be staged in a generated co-op role; the original game is not modified.'
}
foreach($d in @($root,$roleDir,(Split-Path -Parent $roleDir),(Join-Path $root 'scripts'))){
    if((Get-Item -LiteralPath $d).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected co-op role directory.'}
}
$files=@(& (Join-Path $PSScriptRoot 'get_bbcoop_scoped_preview_files_qa.ps1'))
$enableDeparture=$files -ccontains 'scoped-v9-departure.marker'
$enableHostJournal=$files -ccontains 'scoped-v9-host-journal.marker'
if($enableHostJournal){
    $actor=Get-Item -LiteralPath (Join-Path $root 'scripts\entity\tactical\actor.nut')
    if(($actor.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       (Get-FileHash -LiteralPath $actor.FullName).Hash -cne '804A7B8241AE2B321F8C952185C7A35D17746640D49E6AA8BB997BFA4AB344B5'){
        throw 'The installed role did not rebuild the owned native actor motion hook.'
    }
    $ownedActor=[IO.File]::ReadAllText($actor.FullName).Replace([string][char]13,'')
    $actorBase=@'
		return this.coopNativeOriginalMovementStep(_tile,_levelDifference);
'@
    $actorGuest=@'
		if("CoopScopedGuestAiRoute" in scope && scope.CoopScopedGuestAiRoute.Owns(this))
			return scope.CoopScopedGuestAiRoute.Step(this,_tile,_levelDifference,this.coopNativeOriginalMovementStep);
		return this.coopNativeOriginalMovementStep(_tile,_levelDifference);
'@
    if([regex]::Matches($ownedActor,[regex]::Escape($actorBase)).Count -ne 1){
        throw 'Missing reviewed local guest route observation seam'
    }
    $ownedActor=$ownedActor.Replace($actorBase,$actorGuest)
    $finishStart=@'
	function onMovementFinish( _tile )
	{
'@
    $finishHook=@'
	function onMovementFinish( _tile )
	{
		local kind=this.m.CurrentMovementType;
		local stock=this.coopNativeOriginalMovementFinish(_tile);
		local scope=this.getroottable();
		if("CoopScopedNativeRecoilEnd" in scope && scope.CoopScopedNativeRecoilEnd.Owns(this))
			scope.CoopScopedNativeRecoilEnd.Record(this,_tile,kind);
		return stock;
	}

	function coopNativeOriginalMovementFinish( _tile )
	{
'@
    if([regex]::Matches($ownedActor,[regex]::Escape($finishStart)).Count -ne 1){
        throw 'Missing reviewed native recoil completion seam'
    }
    [IO.File]::WriteAllText($actor.FullName,$ownedActor.Replace($finishStart,$finishHook),[Text.UTF8Encoding]::new($false))
}
if($enableDeparture -and !(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'scoped-preview-mixed.marker') -PathType Leaf)){
    throw 'Disengagement support needs the reviewed mixed preview encounter.'
}
foreach($relative in $files){
    if(!$relative.StartsWith('src\scripts\',[StringComparison]::Ordinal)){continue}
    $from=Join-Path $PSScriptRoot $relative
    $name=[IO.Path]::GetFileName($from)
    $to=Join-Path $root ('scripts\'+$name)
    if($name -ceq 'coop_scoped_departure_thug.nut'){
        if(!$enableDeparture){continue}
        $folder=Join-Path $root 'scripts'
        foreach($part in 'entity','tactical','enemies'){
            $folder=Join-Path $folder $part
            if(!(Test-Path -LiteralPath $folder)){ $null=New-Item -ItemType Directory -Path $folder }
            $dir=Get-Item -LiteralPath $folder
            if(!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){
                throw 'Redirected co-op enemy script folder.'
            }
        }
        $to=Join-Path $folder $name
        if(Test-Path -LiteralPath $to){throw 'Duplicate scoped disengagement enemy script.'}
    }
    if((Get-Item -LiteralPath $from).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected scoped preview source.'}
    [IO.File]::Copy($from,$to,$true)
}
& (Join-Path $PSScriptRoot 'stage_bbcoop_departure_actors.ps1') -Mod $root
& (Join-Path $PSScriptRoot 'test_bbcoop_world_combat_admission_overlay_qa.ps1') $root
& (Join-Path $PSScriptRoot 'test_bbcoop_world_encounter_intent_overlay_qa.ps1') $root
& (Join-Path $PSScriptRoot 'test_bbcoop_dynamic_world_battle_overlay_qa.ps1') $root
$mixedMarker=Join-Path $PSScriptRoot 'scoped-preview-mixed.marker'
if(Test-Path -LiteralPath $mixedMarker -PathType Leaf){
    if((Get-Item -LiteralPath $mixedMarker).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        [IO.File]::ReadAllText($mixedMarker).Trim() -cne 'BB-COOP-SCOPED-MIXED-1'){throw 'Invalid co-op mixed-preview marker.'}
    & (Join-Path $PSScriptRoot 'test_bbcoop_mixed_enemy_overlay_qa.ps1') $root -RuntimePreview
}
$wf=Join-Path $root 'scripts\states\world_state.nut'
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Scoped preview seam differs: $Old"}
    $Text.Replace($Old,$New)
}
if($enableDeparture){
    $scene=Get-Item -LiteralPath (Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
    if($scene.PSIsContainer -or ($scene.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Redirected scoped disengagement encounter.'
    }
    $c=[IO.File]::ReadAllText($scene.FullName).Replace([string][char]13,'')
    $a='        local enemy = this.Tactical.spawnEntity(plan.EnemyScript,12,15-12/2);'
    $b=@"
        local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/coop_scoped_departure_thug",12,15-12/2);
        if (enemy == null || !("coopHasDepartureWitness" in enemy) || !enemy.coopHasDepartureWitness())
            throw "scoped-preview-departure-enemy-not-ready";
        this.logInfo("COOP_PREVIEW_DEPARTURE_READY role="+plan.Role);
"@
    $c=Replace-One $c $a $b
    [IO.File]::WriteAllText($scene.FullName,$c)
}else{
    $scene=Get-Item -LiteralPath (Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut')
    if($scene.PSIsContainer -or ($scene.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Redirected scoped encounter.'
    }
    $c=[IO.File]::ReadAllText($scene.FullName)
    $c=Replace-One $c 'this.Tactical.spawnEntity(plan.EnemyScript,12,15-12/2);' 'this.Tactical.spawnEntity(this.new("scripts/coop_departure_spawn_map").resolve(plan.EnemyScript),12,15-12/2);'
    [IO.File]::WriteAllText($scene.FullName,$c)
}
$a='		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false };'
$b=@'
		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false,
			Money=this.World.Assets.getMoney(), Source=src, CountA=a.len(), CountB=b.len() };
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
			local opponent=state.Role == "party_A" ? state.Source.NPC : state.Source.Marker;
			if (!("Left" in state) || opponent == null || !opponent.isAlive() ||
				(state.Role == "party_A" && ""+opponent.getID() != state.Opponent))
				throw "scoped-preview-return-not-confirmed";
			local final=state.Flow.settleOwn(root,this.World.getPlayerRoster(),this.World.Assets,this.World.Statistics.getFlags());
			if (final == null) throw "scoped-preview-cannot-settle-own-company";
			// This world party was created for the one prepared preview
			// encounter. Retire it on either completed result so a saved
			// preview cannot reopen the fight. Real campaign parties are
			// not handled by this preview runtime.
			opponent.die();
			if (opponent.isAlive()) throw "scoped-preview-opponent-remained";
			if (state.Flow.m.Routed) this.logInfo("COOP_PREVIEW_ROUTED_TRIAL_CLEARED role="+state.Role);
			state.Returned <- true;
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime = 0;
			this.setPause(true);
			this.Stash.setLocked(false);
			this.show();
			local stash=state.Role == "party_A" ? "bbcoop_qa_campaign_result_A" : "bbcoop_qa_campaign_result_B";
			this.saveCampaign(stash,stash);
			this.logInfo("COOP_PREVIEW_FALLEN role="+state.Role+" count="+final.Local.Fallen.len());
			this.logInfo("COOP_PREVIEW_WORLD_SAVED role="+state.Role+" result="+state.Flow.m.Result+
				" hpLoss="+final.Local.HP.tointeger()+" armorLoss="+final.Local.Armor.tointeger());
			return;
		}
'@
$w=Replace-One $w $a $b
$t=Replace-One $t 'rows.len() != 7 || enemy == null' 'rows.len() != state.CountA+state.CountB || enemy == null'
$t=Replace-One $t 'if (numA != 3 || numB != 4 || !gate.recordHostTurn(actor,"1") ||' 'if (numA != state.CountA || numB != state.CountB || !gate.recordHostTurn(actor,"1") ||'
$a=@'
			this.setInputLocked(true); // Engine witness, never a user session.
			this.Tactical.update();
			return;
'@
$b=@'
			root.coopNativeWorldSnapshot();
			if (state.Noted && !("Driver" in state))
			{
				local roster=this.m.Scenario.getQARows(), enemy=this.m.Scenario.getQAEnemy();
				local gate=root.CoopTacticalOwnership, enemies=[{Slot=1,Actor=enemy}];
				if ("EnemyWitness" in this.m.Scenario.m)
				{
					enemies=[];
					foreach (i,row in this.m.Scenario.m.EnemyWitness)
						enemies.push({Slot=i+1,Actor=row.Actor});
					this.logInfo("COOP_PREVIEW_ENEMY_ROSTER role="+state.Role+" count="+enemies.len());
				}
				state.Enemies <- enemies;
				state.Driver <- this.new("scripts/coop_scoped_battle_driver");
				local hasPowder="coopNativeTacticalKitProtocol" in root &&
					root.coopNativeTacticalKitProtocol()=="POWDER1";
				if (!state.Driver.start({Role=state.Role,Battle=state.Encounter,Gate=gate,Rows=roster,
					AllowBoundedHandgonneReload=hasPowder,
					EnemyFallRecovery=true,Enemies=enemies,AllowRetreat=true,AllowBoundedCrossbow=true,AllowKitActions=true},root,this.Tactical,this.Const))
					throw "scoped-preview-input-not-ready";
				state.Flow <- this.new("scripts/coop_scoped_victory_flow");
				if (!state.Flow.arm(root,{Role=state.Role,Encounter=state.Encounter,Opponent=state.Opponent,
					Money=state.Money,Loot=state.Source.LootTotal})) throw "scoped-preview-victory-not-ready";
				this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);
			}
			if (this.m.IsExitingToMenu) return;
			if (state.Noted && "Driver" in state && !("PreviewError" in state))
			{
				local enemy=this.m.Scenario.getQAEnemy();
				try
				{
					if ("RoutPending" in state && this.Tactical.Entities.isEnemyRetreating() &&
						state.Driver.m.Channel.m.Flight == null && state.Driver.m.Controls.pending() == null && state.Driver.m.AI == null)
					{
						delete state.RoutPending;
						// Preview default is the stock "It's over" result. The
						// shared victory still needs both exact native witnesses.
						this.Tactical.Entities.makeAllHostilesRetreat();
						this.Tactical.Entities.setLastCombatResult(this.Const.Tactical.CombatResult.EnemyRetreated);
						this.Tactical.Entities.checkCombatFinished(true);
						this.logInfo("COOP_PREVIEW_ROUT_LET_GO role="+state.Role);
					}
					local routed=this.Tactical.Entities.isCombatFinished() &&
						this.Tactical.Entities.getCombatResult() == this.Const.Tactical.CombatResult.EnemyRetreated &&
						state.Driver.m.Channel.m.Flight == null;
					if (!routed)
						this.coopRefreshKitAction(state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
							function(seed){this.Math.seedRandomString(seed);}.bindenv(this)));
					// When an enemy dies during its own action, wait for the same
                    // native result to be acknowledged before applying victory.
                    local enemiesDefeated=state.Driver.m.AI==null;
					foreach (row in state.Enemies)
						if (row.Actor.isAlive()) enemiesDefeated=false;
					if (state.Flow.m.Result == null && (enemiesDefeated || routed) &&
						state.Driver.m.Channel.m.Flight == null)
					{
						this.Tactical.Entities.checkCombatFinished(true);
						if (!state.Flow.acceptNative(root,this.m.Scenario.getQARows(),this.Tactical.Entities,this.Const,
							root.CoopTacticalOwnership,this.World.Assets,this.World.Statistics.getFlags(),
							this.Tactical.getRetreatRoster(),state.Driver.m.Swaps))
							throw "scoped-preview-victory-state";
						state.Driver.stop(root);
						this.logInfo("COOP_PREVIEW_VICTORY role="+state.Role+" "+state.Flow.m.Result);
					}
					if (state.Flow.readyToReturn(root))
					{
						state.Left <- true;
						this.exitTactical();
						return;
					}
				}
				catch (e)
				{
					state.PreviewError <- true;
					state.Driver.stop(root);
					this.logWarning("COOP_PREVIEW_BATTLE_STOPPED "+e);
					this.showDialogPopup("Co-op preview", "The battle could not be synchronized. Return to the main menu and resume the last shared checkpoint. This battle will not be saved.",
						this.onQuitToMainMenu.bindenv(this), null);
				}
			}
			local localTurn="Driver" in state && state.Driver.localInput(this.Tactical);
			if (!this.coopCanLocalInput(this.Tactical.TurnSequenceBar.getActiveEntity())) this.cancelCurrentAction();
			this.setInputLocked(!localTurn);
			if (localTurn) this.updateCurrentEntity();
			this.Tactical.CameraDirector.update();
			this.Tactical.getCamera().update();
			this.Tactical.update();
			this.updateScene();
			this.updateOrientationOverlays();
			this.updateCameraScrolling();
			this.m.Factions.update();
			return;
'@
$t=Replace-One $t $a $b
if($enableHostJournal){
    $t=Replace-One $t 'AllowBoundedHandgonneReload=hasPowder,' 'HostActionJournalV1=true,AllowHostExtendedStances=true,AllowGuestExtendedStances=true,AllowBoundedHandgonneReload=hasPowder,'
    $idle=@'
	function onProcessAI()
	{
'@
    $filtered=@'
	function onProcessAI()
	{
		local scope=this.getroottable();
		if("CoopScopedNative" in scope && scope.CoopScopedNative!=null && "Driver" in scope.CoopScopedNative &&
		   "HostActionJournalV1" in scope.CoopScopedNative.Driver.m.Ctx &&
		   scope.CoopScopedNative.Driver.m.Ctx.HostActionJournalV1)
			return; // only the host's serialized native think runs inside the action journal
'@
    $t=Replace-One $t $idle $filtered
}
$a=@'
	function executeEntitySkill( _activeEntity, _targetTile )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
'@
$b=@'
	function executeEntitySkill( _activeEntity, _targetTile )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
		local scope=this.getroottable();
		if ("CoopScopedNative" in scope)
		{
			if ((this.m.SelectedSkillID == "actives.reload_bolt" || this.m.SelectedSkillID == "actives.reload_handgonne") && _targetTile != null &&
				_activeEntity.getTile().ID == _targetTile.ID && "Driver" in scope.CoopScopedNative)
				scope.CoopScopedNative.Driver.submit(this.m.SelectedSkillID=="actives.reload_handgonne"?"reload-powder":"reload",_activeEntity,null,null,this.Tactical,this.Const);
			else if ("CoopScopedAttackIntent" in scope && _targetTile != null)
            {
                if(this.m.SelectedSkillID=="actives.stab" && "CoopTwinPairOrder" in scope &&
                    "DynamicHand" in scope.CoopTwinPairOrder && scope.CoopTwinPairOrder.DynamicHand==true &&
                    scope.CoopTwinPairOrder.Actor==_activeEntity.getID())
                {
                    if(!("coopQaSelectedTwinHand" in this)) return;
                    local h=this.coopQaSelectedTwinHand(_activeEntity);
                    if(h!=null) scope.CoopScopedAttackIntent(_activeEntity,_targetTile,this.m.SelectedSkillID,h.Slot);
                }
                else scope.CoopScopedAttackIntent(_activeEntity,_targetTile,this.m.SelectedSkillID);
            }
			return;
		}
'@
$t=Replace-One $t $a $b
$a=@'
	function executeEntityTravel( _activeEntity, _mouseEvent )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
		local root = this.getroottable();
		if ("CoopQACampaignEncounter" in root)
'@
$b=@'
	function executeEntityTravel( _activeEntity, _mouseEvent )
	{
		if (!this.coopCanLocalInput(_activeEntity)) return;
		local root = this.getroottable();
		if ("CoopQACampaignEncounter" in root || "CoopScopedNative" in root)
'@
$t=Replace-One $t $a $b
$a=@'
		return root.CoopQAMoveIntent(_actor, _tile);
'@
$b=@'
		local accepted=root.CoopQAMoveIntent(_actor, _tile);
		if (!accepted && "CoopScopedNative" in root)
		{
			this.Cursor.setCursor(this.Const.UI.Cursor.Denied);
			this.logInfo("COOP_PREVIEW_MOVE_REFUSED role="+root.coopNativeLocalPartyId()+
				" from="+_actor.getTile().ID+" to="+_tile.ID);
		}
		return accepted;
'@
$t=Replace-One $t $a $b
$a=@'
	function turnsequencebar_onCheckEnemyRetreat()
	{
'@
$b=@'
	function turnsequencebar_onCheckEnemyRetreat()
	{
		local scope=this.getroottable();
		if ("CoopScopedNative" in scope)
		{
			// There is no independent modal decision in a shared preview
			// battle. Keep native routing; let play continue on both peers.
			if (this.Time.getRound() >= 2 && !this.Tactical.Entities.isCombatFinished() && !this.m.IsAutoRetreat)
			{
				this.Tactical.Entities.checkEnemyRetreating();
				local state=scope.CoopScopedNative;
				if (this.Tactical.Entities.isEnemyRetreating() && !("RoutNoted" in state))
				{
					state.RoutNoted <- true;
					state.RoutPending <- true;
					this.logInfo("COOP_PREVIEW_ROUT_WITHOUT_LOCAL_MODAL role="+state.Role);
				}
			}
			this.Tactical.TurnSequenceBar.setBusy(false);
			return;
		}
'@
$t=Replace-One $t $a $b
$a=@'
		else if (_stateName == "TacticalFromWorldState" && _message == "QuitToMenu")
		{
'@
$b=@'
		else if (_stateName == "TacticalFromWorldState" && _message == "QuitToMenu")
		{
			if ("CoopScopedNative" in this.getroottable())
			{
				// Skip the stock Ironman autosave on a failed shared fight.
				this.m.ExitGame = true;
				this.LoadingScreen.show();
				return;
			}
'@
$w=Replace-One $w $a $b
$a=@'
				local coopActive = this.Tactical.TurnSequenceBar.getActiveEntity();
				if (coopActive != null && coopActive.isPlayerControlled() &&
					!this.coopCanLocalInput(coopActive)) return true;
'@
$b=@'
				local coopActive = this.Tactical.TurnSequenceBar.getActiveEntity();
				if (coopActive != null && coopActive.isPlayerControlled() &&
					!this.coopCanLocalInput(coopActive)) return true;
				local scope=this.getroottable();
				if ("CoopScopedNative" in scope && _key.getModifier() != 1)
				{
					switch (_key.getKey())
					{
					case 16: // F ends the current turn.
						this.Tactical.TurnSequenceBar.onNextTurnButtonPressed();
						return true;
					case 28: // R
						this.Tactical.TurnSequenceBar.onEndTurnAllButtonPressed();
						return true;
					case 39: // Space: postpone the current fighter.
					case 44:
					case 40:
						this.Tactical.TurnSequenceBar.onWaitTurnButtonPressed();
						return true;
					}
				}
'@
$t=Replace-One $t $a $b
$a=@'
		this.m.CharacterScreen <- this.new("scripts/ui/screens/character/character_screen");
'@
$b=@'
		this.m.CharacterScreen <- this.new("scripts/ui/screens/character/character_screen");
		this.coopBindPreviewInventory();
'@
$t=Replace-One $t $a $b
$a=@'
	function showCharacterScreen( _forced = false )
	{
'@
$b=@'
	function coopRefreshKitAction( _action )
	{
		if (_action == null) return;
		if (_action.Kind == "move" && "Reaction" in _action.After)
		{
			// This outcome is delivered only after both clients compare the native
			// reaction. Keep stock damage messages and state the movement result.
			local a=_action.Order.Query.Actor, after=_action.After, dst=_action.Order.Query.Target.SquareCoords;
			local result=after.Reaction.slice(0,2), hit=result=="1,";
			local reached=after.X==dst.X && after.Y==dst.Y;
			local feedback=hit ? " was hit by an attack of opportunity." :
				(result=="0," ? " evaded an attack of opportunity (miss)." :
					" faced an attack of opportunity (hit not confirmed).");
			this.Tactical.EventLog.logEx(this.Const.UI.getColorizedEntityName(a)+feedback+
				(reached ? " Movement completed." : " Movement interrupted."));
			return;
		}
		local skill=_action.Kind == "melee" ? _action.Order.Query.Skill : null;
		local equipmentSkill=_action.Kind == "melee" &&
			(skill == "actives.shoot_bolt" || skill == "actives.fire_handgonne" || skill == "actives.bash" || skill == "actives.knock_back" ||
			 skill == "actives.split_shield");
		if (_action.Kind != "swap" && _action.Kind != "reload" && _action.Kind != "reload-powder" && _action.Kind != "stance" && !equipmentSkill) return;
		this.cancelCurrentAction();
		this.Tactical.TurnSequenceBar.updateEntity(_action.Order.Query.Actor.getID());
		this.logInfo("COOP_PREVIEW_KIT_COMMITTED kind="+_action.Kind+" owner="+_action.Order.Query.Owner);
	}

	function coopBindPreviewInventory()
	{
		local screen=this.m.CharacterScreen, tactical=this;
		local root=this.getroottable(), original=screen.onEquipBagItem;
		local game=this.Tactical, constants=this.Const;
		screen.onEquipBagItem=function(data)
		{
			if (!("CoopScopedNative" in root)) return original.call(this,data);
			local state=root.CoopScopedNative, active=game.TurnSequenceBar.getActiveEntity();
			if (!("Driver" in state) || active == null || typeof data != "array" || data.len() < 2 ||
				data[0] != active.getID() || !state.Driver.localInput(game)) return null;
			local items=active.getItems();
			for (local i=0;i<items.getUnlockedBagSlots();++i)
			{
				local item=items.getItemAtBagSlot(i);
				if (item == null || item.getInstanceID() != data[1]) continue;
				if (state.Driver.submit("swap",active,null,i,game,constants))
					tactical.hideCharacterScreen();
				break;
			}
			return null;
		};
		// Unsynchronized ground loot, bag reordering and character edits
		// are not available in a shared tactical scene.
		foreach (name in ["onSortButtonClicked","onDismissCharacter","onDiceThrow","onUnlockPerk",
			"onSwapInventoryItem","onDestroyInventoryItem","onRepairInventoryItem",
			"onEquipInventoryItem","onDropInventoryItemIntoBag","onSwapBagItem",
			"onDropBagItemIntoInventory","onDropPaperdollItem","onDropPaperdollItemIntoBag",
			"onUpdateNameAndTitle","onCommitStatsIncreaseValues","onUpdateRosterPosition"])
		{
			local stock=screen[name];
			screen[name]=function(...)
			{
				if ("CoopScopedNative" in root) return null;
				local args=[this];
				args.extend(vargv);
				return stock.acall(args);
			};
		}
	}

	function showCharacterScreen( _forced = false )
	{
		local scope=this.getroottable();
		if ("CoopScopedNative" in scope &&
			(!("Driver" in scope.CoopScopedNative) || !scope.CoopScopedNative.Driver.localInput(this.Tactical))) return;
'@
$t=Replace-One $t $a $b
$bar=Join-Path $root 'scripts\ui\screens\tactical\modules\turn_sequence_bar\turn_sequence_bar.nut'
$ui=[IO.File]::ReadAllText($bar).Replace([string][char]13,'')
$a=@'
	function onEndTurnAllButtonPressed()
	{
		if ("CoopQACampaignEncounter" in this.getroottable()) return;
'@
$b=@'
	function onEndTurnAllButtonPressed()
	{
		local scope=this.getroottable();
		if ("CoopScopedNative" in scope)
		{
			local state=scope.CoopScopedNative, actor=this.getActiveEntity();
			if (!("Driver" in state) || !state.Driver.localInput(this.Tactical) ||
				state.Driver.m.SkipRound == this.Time.getRound()) return;
			this.Tactical.State.showDialogPopup("End Round", "Skip the remaining turns for your fighters in this round?", function()
			{
				if (this.getActiveEntity() == actor)
					state.Driver.skipRound(actor,this.Tactical,this.Time,this.Const);
			}.bindenv(this), null);
			return;
		}
		if ("CoopQACampaignEncounter" in scope) return;
'@
$ui=Replace-One $ui $a $b
$a=@'
	function onWaitTurnButtonPressed()
	{
'@
$b=@'
	function coopCanWaitTurn( _actor )
	{
		if (_actor == null || this.m.IsBattleEnded ||
			this.m.CurrentEntities.len() < 2 || this.getActiveEntity() == null || this.getActiveEntity().getID() != _actor.getID() ||
			_actor.isWaitActionSpent() ||
			_actor.getID() == this.m.CurrentEntities[this.m.CurrentEntities.len()-1].getID())
			return false;
		return true;
	}

	function onWaitTurnButtonPressed()
	{
		local scope=this.getroottable();
		if ("CoopScopedNative" in scope)
		{
			local state=scope.CoopScopedNative;
			if ("Driver" in state)
				state.Driver.submit("wait",this.getActiveEntity(),null,null,this.Tactical,this.Const);
			return;
		}
'@
$ui=Replace-One $ui $a $b
$a=@'
		this.updateCamera(_mouse);

		if (this.isInputLocked())
'@
$b=@'
		this.updateCamera(_mouse);

		// Looking around never sends a combat order or needs turn ownership.
		if ("CoopScopedNative" in this.getroottable() && _mouse.getID() == 7 &&
			(_mouse.getState() == 3 || _mouse.getState() == 4))
		{
			this.Tactical.getCamera().zoomBy(_mouse.getState() == 3 ? -0.3 : 0.3);
			return true;
		}
		if (this.isInputLocked())
'@
$t=Replace-One $t $a $b
if($enableHostJournal){
    $waitStart=@'
	function entityWaitTurn( _entity )
	{
'@
    $waitGuard=@'
	function coopAiWaitReady( _entity )
	{
		if(_entity==null||this.m.IsBattleEnded||this.m.IsLocked||this.m.CurrentEntities.len()<2||
			_entity.isWaitActionSpent()||this.Time.hasEventScheduled(this.TimeUnit.Virtual)||this.Tactical.State.isPaused())
			return false;
		local active=this.getActiveEntity(),q=this.m.CurrentEntities;
		return active!=null&&active.getID()==_entity.getID()&&q[0].getID()==_entity.getID()&&
			q[q.len()-1].getID()!=_entity.getID();
	}

	function entityWaitTurn( _entity )
	{
		local scope=this.getroottable();
		if ("CoopScopedHostAiMotion" in scope && scope.CoopScopedHostAiMotion.journalWaitEnabled() &&
			scope.CoopScopedHostAiMotion.ownsMotion(_entity))
			return scope.CoopScopedHostAiMotion.captureNativeWait(this,_entity);
'@
    $ui=Replace-One $ui $waitStart $waitGuard
}
[IO.File]::WriteAllText($bar,$ui)
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
