[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable role-qa mod may receive the company withdrawal fixture.'
}
foreach($leaf in @('coop_scoped_company_withdrawal.nut','coop_retreat_world_settlement.nut')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $leaf) -Destination (Join-Path $root "scripts\$leaf")
}
$tf=Join-Path $root 'scripts\states\tactical_state.nut'
$wf=Join-Path $root 'scripts\states\world_state.nut'
$cf=Join-Path $root 'scripts\scenarios\tactical\coop_campaign_battle_qa.nut'
$t=[IO.File]::ReadAllText($tf).Replace([string][char]13,'')
$w=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
$c=[IO.File]::ReadAllText($cf).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Company withdrawal seam missing: $Old"}
    $Text.Replace($Old,$New)
}
$c=Replace-One $c 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 30 : (i == 3 ? 16 : (i == 2 ? 12 : 13)));' 'local x = side == 0 ? (i == 0 ? 9 : 11) : (i == 0 ? 30 : 31);'
$c=Replace-One $c 'if (side == 0 && i == 1) actor.getBaseProperties().Initiative=189;' 'if (side == 0 && i == 1) actor.getBaseProperties().Initiative=111;
                if (side == 1 && i > 0) actor.getBaseProperties().Initiative=194-i;'
$c=Replace-One $c 'actor.getBaseProperties().Initiative = 145;' 'actor.getBaseProperties().Initiative = 188;'
$c=Replace-One $c 'enemy.getBaseProperties().Initiative = 135;' 'enemy.getBaseProperties().Initiative = 100;'
$t=Replace-One $t 'result.After.Next != "party_A:2" || result.After.Epoch != "3"' 'result.After.Next.find("party_B:") != 0 || result.After.Epoch != "3"'
$t=Replace-One $t 'gate.canLocalOrder(turnbar.getActiveEntity(),turnbar.getActiveEntity(),"3") != (state.Role == "party_A")' 'gate.canLocalOrder(turnbar.getActiveEntity(),turnbar.getActiveEntity(),"3") != (state.Role == "party_B")'
$t=Replace-One $t 'survivor=1 next=party_A:2");' 'survivor=1 next="+result.After.Next);'
$a=@'
			local state=root.CoopScopedNative;
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
'@
$b=@'
			local state=root.CoopScopedNative;
			local actor=this.Tactical.TurnSequenceBar.getActiveEntity();
			if ("GuestLeaves" in state)
			{
				this.setInputLocked(true);
				this.Tactical.update();
				return;
			}
			if ("HostRemains" in state)
			{
				local scope=this.new("scripts/coop_encounter_snapshot").decode(root.coopNativeEncounterSnapshot());
				if (scope == null || scope.A.Id != state.Encounter || scope.B.Id != "0" ||
					this.Tactical.Entities.isCombatFinished() || this.World.State.isVisible() ||
					!this.m.Scenario.getQAEnemy().isAlive())
					throw "COMPANY_WITHDRAW_QA_HOST_NOT_IN_BATTLE";
				if (!("HostContinues" in state) && actor != null && actor.isPlayerControlled())
				{
					local order=this.Tactical.TurnSequenceBar.getActiveEntity();
					state.HostContinues <- order.getID();
					this.Tactical.TurnSequenceBar.initNextTurn();
				}
				if ("HostContinues" in state && actor != null && actor.getID() != state.HostContinues && !("HostProof" in state))
				{
					state.HostProof <- true;
					this.logInfo("COOP_COMPANY_WITHDRAW_QA_HOST_ADVANCED battle="+state.Encounter);
				}
				if ("HostProof" in state && !("MotionProof" in state) &&
					root.coopNativeWorldSnapshot().find(";B="+state.Goal+";") != null)
				{
					state.MotionProof <- true;
					this.logInfo("COOP_COMPANY_WITHDRAW_QA_HOST_SAW_GUEST tile="+state.Goal);
				}
				this.Tactical.CameraDirector.update();
				this.Tactical.getCamera().update();
				this.Tactical.update();
				this.updateScene();
				this.m.Factions.update();
				return;
			}
'@
$t=Replace-One $t $a $b
$i=$t.IndexOf('				else if (d.Phase == 44)',[StringComparison]::Ordinal)
$j=$t.IndexOf([char]10+'			}'+[char]10+'			local controlsLive=',$i,[StringComparison]::Ordinal)
if($i -lt 0 -or $j -le $i){throw 'Company withdrawal progression seam missing'}
$b=@'
				else if (d.Phase == 4)
				{
					if (this.Time.getRealTimeF()-d.At > 25.0) throw "COMPANY_WITHDRAW_QA_FIGHTERS_TIMEOUT";
					if (state.Role == "party_B" && d.Driver.localInput(this.Tactical) &&
						gate.ownerOf(actor.getID()) == "party_B")
					{
						this.topbar_options_onFleeButtonClicked();
						if (d.Controls.pending() == null) throw "COMPANY_WITHDRAW_QA_EDGE_BUTTON";
					}
					local out=d.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					if (out != null)
					{
						if (out.Kind != "retreat" || out.Order.Query.Owner != "party_B") throw "COMPANY_WITHDRAW_QA_WRONG_ACTION";
						if (out.After.Next.find("party_A:") == 0)
						{
							state.CompanyWithdrawal <- this.new("scripts/coop_scoped_company_withdrawal");
							local wire=root.coopNativeWorldSnapshot(), coords=this.new("scripts/coop_encounter_snapshot").pieces(wire,59);
							if (coords.len() != 6 || coords[4].find("B=") != 0) throw "COMPANY_WITHDRAW_QA_WORLD_COORD";
							local before=this.new("scripts/coop_world_sync").parsePair(coords[4].slice(2));
							if (before == null) throw "COMPANY_WITHDRAW_QA_WORLD_COORD";
							state.Goal <- (before.X-1)+","+before.Y;
							state.MoneyBefore <- this.World.Assets.getMoney();
							if (!state.CompanyWithdrawal.prepare(root,{Role=state.Role,Battle=state.Encounter,Opponent=state.Opponent,
								Gate=gate,Rows=rows,Retreated=this.Tactical.getRetreatRoster(),Time=this.Time}))
								throw "COMPANY_WITHDRAW_QA_ROSTER_NOT_READY";
							d.Driver.stop(root);
							d.Phase=5;
						}
					}
				}
				else if (d.Phase == 5 && state.CompanyWithdrawal.tick(root))
				{
					delete root.CoopTacticalOwnership;
					if (state.Role == "party_B")
					{
						state.GuestLeaves <- true;
						this.exitTactical();
					}
					else state.HostRemains <- true;
					return;
				}
'@
$t=$t.Substring(0,$i)+$b+$t.Substring($j)
$a=@'
	function onReturnedFromTactical()
	{
		local root = this.getroottable();
'@
$b=@'
	function onReturnedFromTactical()
	{
		local root = this.getroottable();
		if ("CoopScopedNative" in root && "GuestLeaves" in root.CoopScopedNative)
		{
			local state=root.CoopScopedNative;
			if ("GuestReturned" in state) return;
			local restored=state.CompanyWithdrawal.restoreGuest(this.World.getPlayerRoster());
			if (restored == null || restored.Count != state.CountB || this.World.Assets.getMoney() != state.MoneyBefore)
				throw "COMPANY_WITHDRAW_QA_LOCAL_SETTLEMENT";
			state.GuestReturned <- true;
			this.initLoadingScreenHandler();
			this.sendMessageToSiblings("FullyLoaded");
			this.Tactical.setActive(false);
			this.Time.setVirtualTime(this.m.CombatStartTime);
			this.m.CombatStartTime = 0;
			this.Stash.setLocked(false);
			this.setAutoPause(false);
			this.setPause(false);
			this.show();
			if (!this.isVisible()) throw "COMPANY_WITHDRAW_QA_GUEST_WORLD_HIDDEN";
			this.logInfo("COOP_COMPANY_WITHDRAW_QA_GUEST_RETURN role=party_B survivors="+restored.Count+" loot=0");
			return;
		}
'@
$w=Replace-One $w $a $b
$a='		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false };'
$b='		_root.CoopScopedNative <- { Role=_s.Role, Encounter=view.B.Id, Opponent=src.HostID, Noted=false, CountB=b.len() };'
$w=Replace-One $w $a $b
$a=@'
	function onUpdate()
	{
		local rootCold = this.getroottable();
'@
$b=@'
	function onUpdate()
	{
		local rootCold = this.getroottable();
		if ("CoopScopedNative" in rootCold && "GuestReturned" in rootCold.CoopScopedNative)
		{
			local target=rootCold.CoopScopedNative, player=this.getPlayer(), tile=player.getTile();
			if (!("Pacing" in target))
			{
				local xy=this.new("scripts/coop_world_sync").parsePair(target.Goal);
				local goal=xy == null ? null : this.World.getTile(xy.X,xy.Y);
				if (goal == null) throw "COMPANY_WITHDRAW_QA_NO_MAP_TARGET";
				local nav=this.World.getNavigator(), settings=nav.createSettings();
				settings.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
				settings.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
				local path=nav.findPath(tile,goal,settings,0);
				if (path.isEmpty()) throw "COMPANY_WITHDRAW_QA_NO_MAP_PATH";
				player.setPath(path);
				target.Pacing <- true;
			}
			if (!("GuestMotion" in target) && ""+tile.Coords.X+","+tile.Coords.Y == target.Goal &&
				rootCold.coopNativePublishPosition(target.Goal) == "ACK")
			{
				target.GuestMotion <- true;
				this.logInfo("COOP_COMPANY_WITHDRAW_QA_GUEST_MOVED tile="+target.Goal);
			}
		}
'@
$w=Replace-One $w $a $b
[IO.File]::WriteAllText($wf,$w)
[IO.File]::WriteAllText($tf,$t)
[IO.File]::WriteAllText($cf,$c)
