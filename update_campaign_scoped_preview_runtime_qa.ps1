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
$files=& (Join-Path $PSScriptRoot 'get_bbcoop_scoped_preview_files_qa.ps1')
foreach($relative in $files){
    if(!$relative.StartsWith('src\scripts\',[StringComparison]::Ordinal)){continue}
    $from=Join-Path $PSScriptRoot $relative
    $to=Join-Path $root ('scripts\'+[IO.Path]::GetFileName($from))
    if((Get-Item -LiteralPath $from).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected scoped preview source.'}
    [IO.File]::Copy($from,$to,$true)
}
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
				if (!state.Driver.start({Role=state.Role,Battle=state.Encounter,Gate=gate,Rows=roster,
					Enemies=enemies,AllowRetreat=true},root,this.Tactical,this.Const))
					throw "scoped-preview-input-not-ready";
				state.Flow <- this.new("scripts/coop_scoped_victory_flow");
				if (!state.Flow.arm(root,{Role=state.Role,Encounter=state.Encounter,Opponent=state.Opponent,
					Money=state.Money,Loot=state.Source.LootTotal})) throw "scoped-preview-victory-not-ready";
				this.logInfo("COOP_PREVIEW_INPUT_READY role="+state.Role);
			}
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
						state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
							function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					local enemiesDefeated=true;
					foreach (row in state.Enemies)
						if (row.Actor.isAlive()) enemiesDefeated=false;
					if (state.Flow.m.Result == null && (enemiesDefeated || routed) &&
						state.Driver.m.Channel.m.Flight == null)
					{
						this.Tactical.Entities.checkCombatFinished(true);
						if (!state.Flow.acceptNative(root,this.m.Scenario.getQARows(),this.Tactical.Entities,this.Const,
							root.CoopTacticalOwnership,this.World.Assets,this.World.Statistics.getFlags(),
							this.Tactical.getRetreatRoster()))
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
					this.showDialogPopup("Co-op preview", "The battle could not be synchronized. No battle reward was saved. Both players should close this test session.", function(){}, function(){});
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
			if ("CoopScopedAttackIntent" in scope && _targetTile != null)
				scope.CoopScopedAttackIntent(_activeEntity,_targetTile,this.m.SelectedSkillID);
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
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
