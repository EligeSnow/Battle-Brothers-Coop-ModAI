[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[switch]$RequireCasualty,[switch]$VerifyReportedMap,[switch]$VerifyFullRoute,[switch]$VerifyStockContract,[switch]$RequireMapClick,[switch]$VerifyTacticalClick,[switch]$VerifyCombatInputs,[switch]$VerifyKitActions,[switch]$VerifyAbort,[switch]$VerifyWait,[switch]$VerifyLocationSafety,[switch]$VerifyRaidContract,[switch]$FocusNativeTurnIn)
$ErrorActionPreference='Stop'
if($FocusNativeTurnIn -and !$VerifyRaidContract){throw 'Focused payout requires the stock raid QA path.'}
$root=(Resolve-Path -LiteralPath $Mod).ProviderPath
if ((Split-Path -Leaf $root) -cne 'mod' -or
    (Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $root))) -cne 'role-qa') {
    throw 'Only a disposable installed preview role may receive the input probe.'
}
$f=Join-Path $root 'scripts\states\tactical_state.nut'
$t=[IO.File]::ReadAllText($f).Replace([string][char]13,'')
function Replace-One([string]$Text,[string]$Old,[string]$New) {
    if([regex]::Matches($Text,[regex]::Escape($Old)).Count -ne 1){throw "Installed preview input seam changed: $Old"}
    $Text.Replace($Old,$New)
}
$a=@'
					state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
'@
$b=@'
					local current=this.Tactical.TurnSequenceBar.getActiveEntity();
					if (this.m.IsEnemyRetreatDialogShown && !("PreviewLocalRetreatObserved" in state))
					{
						state.PreviewLocalRetreatObserved <- true;
						this.logInfo("COOP_PREVIEW_QA_LOCAL_RETREAT_MODAL role="+state.Role+
							" busy="+this.Tactical.TurnSequenceBar.m.IsBusy);
					}
					if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();
					if (this.Time.getRealTimeF()-state.PreviewProbeAt >= (state.Role == "party_A" ? 4.0 : 1.5) && !("PreviewProbeAwake" in state))
					{
						if (state.Driver.m.Channel.m.Flight != null || state.Driver.m.Controls.pending() != null ||
							!enemy.isAlive() || root.CoopTacticalOwnership.m.LastEpoch != "1")
							throw "INSTALLED_PREVIEW_QA_AUTOMATIC_INPUT";
						state.PreviewProbeAwake <- true;
						this.logInfo("COOP_PREVIEW_IDLE_CONFIRMED role="+state.Role);
					}
					local mark=null, nearest=999;
					if (current != null && current.isPlacedOnMap())
					{
						local rows="Enemies" in state ? state.Enemies : [{Actor=enemy}];
						foreach (row in rows)
							if (row.Actor != null && row.Actor.isAlive() && row.Actor.isPlacedOnMap())
							{
								local distance=current.getTile().getDistanceTo(row.Actor.getTile());
								if (distance < nearest) { nearest=distance; mark=row.Actor; }
							}
					}
					if ("PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical) && mark != null)
					{
						local controls=state.Driver.m.Controls, tile=mark.getTile(), own=current.getTile(), sent=false;
						local q=controls.query(current,current,1,tile,null);
						if (q != null)
						{
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
							{
								q.Skill=skill;
								if (controls.proposal("melee",q,this.Tactical,this.Const) == null) continue;
								this.m.SelectedSkillID=skill;
								this.executeEntitySkill(current,tile);
								sent=controls.pending() != null;
								if (sent) break;
							}
							if (!sent)
							{
								local distance=own.getDistanceTo(tile), candidate=null;
								for (local d=0;d<6;++d)
								{
									if (!own.hasNextTile(d)) continue;
									local neighbor=own.getNextTile(d);
									if (neighbor == null || neighbor.getDistanceTo(tile) >= distance) continue;
									local request=controls.query(current,current,1,neighbor,null);
									if (controls.proposal("move",request,this.Tactical,this.Const) == null) continue;
									candidate=neighbor;
									distance=neighbor.getDistanceTo(tile);
								}
								if (candidate != null) sent=this.coopConfirmMoveFromUI(current,candidate);
							}
							if (!sent) this.Tactical.TurnSequenceBar.onNextTurnButtonPressed();
						}
					}
					local outcome=state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					if (outcome != null)
						this.logInfo("COOP_PREVIEW_QA_ACTION role="+state.Role+" kind="+outcome.Kind+" epoch="+
							root.CoopTacticalOwnership.m.LastEpoch);
'@
$route=@'
					if (!routed)
						state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
							function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
'@
if(!$t.Contains($route.Replace([string][char]13,''))){
    $route=@'
					if (!routed)
						this.coopRefreshKitAction(state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
							function(seed){this.Math.seedRandomString(seed);}.bindenv(this)));
'@
    $b=$b.Replace('					if (outcome != null)','					this.coopRefreshKitAction(outcome);'+[Environment]::NewLine+'					if (outcome != null)')
}
if($VerifyRaidContract){
    $a=@'
					if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();
'@
    $b0=@'
					if ("LocationResult" in state && !("PreviewProbeAwake" in state))
					{
						// Only the disposable contract test shortens enemy HP.
						// Keep real troops, equipment, movement, AI and attacks.
						foreach(testEnemy in state.Enemies)
							if (testEnemy.Actor.isAlive()) testEnemy.Actor.setHitpoints(this.Math.min(__BB_QA_RAID_HP__,testEnemy.Actor.getHitpoints()));
						state.PreviewProbeAwake <- true;
						this.logInfo("COOP_STOCK_BANDIT_QA_RAID_STARTED role="+state.Role);
					}
					if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();
'@
    $a=$a.Replace([string][char]13,'');$b0=$b0.Replace([string][char]13,'').Replace('__BB_QA_RAID_HP__',$(if($FocusNativeTurnIn){'1'}else{'10'}))
    if([regex]::Matches($b.Replace([string][char]13,''),[regex]::Escape($a)).Count -ne 1){throw 'Stock raid probe init seam missing'}
    $b=$b.Replace([string][char]13,'').Replace($a,$b0)
}
if($t.Contains($route.Replace([string][char]13,''))){
    $a=$route.Replace([string][char]13,'')
    $b=$b.Replace('local outcome=state.Driver.tick','local outcome=routed ? null : state.Driver.tick')
}
$t=Replace-One $t $a $b
if($VerifyFullRoute){
    $start=@'
						local q=controls.query(current,current,1,tile,null);
						if (q != null)
'@
    $patched=@'
						local q=controls.query(current,current,1,tile,null);
						if (q != null && state.Role == "party_A" && !("PreviewFullRouteSent" in state))
						{
							local selected=null, best=9999;
							for (local d=0; d<6; ++d)
							{
								if (!own.hasNextTile(d)) continue;
								local n=own.getNextTile(d);
								for (local e=0; e<6; ++e)
								{
									if (!n.hasNextTile(e)) continue;
									local dest=n.getNextTile(e);
									if (own.getDistanceTo(dest) != 2) continue;
									local dist=dest.getDistanceTo(tile);
									if (dist >= best) continue;
									local request=controls.query(current,current,1,dest,null);
									local wire=controls.proposal("move",request,this.Tactical,this.Const);
									if (wire == null || wire.find(";path=2,") == null) continue;
									selected=dest;
									best=dist;
								}
							}
							if (selected == null || !this.coopConfirmMoveFromUI(current,selected))
								throw "PREVIEW_FULL_ROUTE_NO_AVAILABLE_TARGET";
							state.PreviewFullRouteSent <- true;
							sent=true;
						}
						if (q != null && !sent)
'@
    $t=Replace-One $t $start $patched
    $mark='					if (outcome != null)'
    $proof=@'
					if (outcome != null && outcome.Kind == "move" &&
						outcome.Order.Query.Owner == "party_A" &&
						outcome.Order.Wire.find(";path=2,") != null && !("PreviewFullRouteProof" in state))
					{
						state.PreviewFullRouteProof <- true;
						this.logInfo("COOP_PREVIEW_FULL_ROUTE_PASS role="+state.Role+" tile="+
							outcome.After.X+","+outcome.After.Y+" ap="+outcome.After.AP+" fat="+outcome.After.Fat);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $mark $proof
}
if($VerifyCombatInputs){
    $start=@'
						if (q != null)
						{
							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
    $new=@'
						if (q != null)
						{
							foreach (row in state.Enemies)
							{
								if (row.Actor == null || !row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
								local target=row.Actor.getTile(), shot=controls.query(current,current,1,target,"actives.shoot_bolt");
								if (controls.proposal("melee",shot,this.Tactical,this.Const) == null) continue;
								this.m.SelectedSkillID="actives.shoot_bolt";
								this.executeEntitySkill(current,target);
								if (controls.pending() == null) throw "PREVIEW_CROSSBOW_INPUT_REFUSED";
								sent=true;
								break;
							}
							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
    $t=Replace-One $t $start $new
    $start='							if (!sent) this.Tactical.TurnSequenceBar.onNextTurnButtonPressed();'
    $new=@'
							if (!sent)
							{
								local key=16;
								local input={ getKey=function(){return key;}, getState=function(){return 0;}, getModifier=function(){return 0;} };
								this.onKeyInput(input);
								if (controls.pending() != null)
									this.logInfo("COOP_PREVIEW_KEY_QUEUED role="+state.Role+" key="+key);
							}
'@
    $t=Replace-One $t $start $new
    $start='					if (outcome != null)'
    $new=@'
					if (outcome != null && outcome.Kind == "melee" && outcome.Order.Query.Skill == "actives.shoot_bolt")
					{
						local p=outcome.Order.Before, a=outcome.After;
						if (a.AP >= p.AP || a.Loaded) throw "PREVIEW_CROSSBOW_INCOMPLETE";
						this.logInfo("COOP_PREVIEW_CROSSBOW_PASS role="+state.Role+" hp="+p.HP+":"+a.HP+" ammo="+a.Ammo);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $start $new
}
if($VerifyWait){
    $start=$t.IndexOf('					local mark=null, nearest=999;')
    $end=if($start -ge 0){$t.IndexOf('					local outcome=',$start)}else{-1}
    if($start -lt 0 -or $end -le $start){throw 'Wait regression input seam missing'}
    $wait=@'
					if (!("PreviewWheel" in state) && "PreviewProbeAwake" in state)
					{
						local cam=this.Tactical.getCamera();
						state.PreviewWheel <- {At=this.Time.getRealTimeF(), Before=cam.Zoom};
						local wheel={getID=function(){return 7;},getState=function(){return 4;}};
						if (!this.onMouseInput(wheel)) throw "PREVIEW_WAIT_ZOOM_INPUT_NOT_HANDLED";
					}
					if ("PreviewWheel" in state && !("PreviewWheelDone" in state) &&
						this.Time.getRealTimeF()-state.PreviewWheel.At >= 0.6)
					{
						if (this.Tactical.getCamera().Zoom <= state.PreviewWheel.Before) throw "PREVIEW_WAIT_ZOOM_UNCHANGED";
						state.PreviewWheelDone <- true;
						this.logInfo("COOP_PREVIEW_TACTICAL_ZOOM_PASS role="+state.Role);
					}
					if (state.Role == "party_A" && "PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical))
					{
						local controls=state.Driver.m.Controls;
						if (!("PreviewWaitWalk" in state))
						{
							local own=current.getTile();
							for (local d=0;d<6;++d)
							{
								if (!own.hasNextTile(d)) continue;
								local tile=own.getNextTile(d);
								if (tile != null && this.coopConfirmMoveFromUI(current,tile))
								{
									state.PreviewWaitWalk <- true;
									break;
								}
							}
							if (!("PreviewWaitWalk" in state)) throw "PREVIEW_WAIT_NO_MOVEMENT";
						}
						else if (!("PreviewWaitSent" in state))
						{
							local input={ getKey=function(){return 39;}, getState=function(){return 0;}, getModifier=function(){return 0;} };
							this.onKeyInput(input);
							local choice=controls.pending();
							if (choice == null || choice.Kind != "wait") throw "PREVIEW_WAIT_KEY_REFUSED";
							state.PreviewWaitSent <- true;
							state.PreviewWaitAP <- current.getActionPoints();
							state.PreviewWaitFat <- current.getFatigue();
						}
					}
'@
    $t=$t.Substring(0,$start)+$wait+[Environment]::NewLine+$t.Substring($end)
    $a='					if (outcome != null)'
    $b=@'
					if (outcome != null && outcome.Kind == "wait" && state.Role == "party_A")
					{
						local actor=outcome.Order.Query.Actor;
						if (actor.getActionPoints() != state.PreviewWaitAP || actor.getFatigue() != state.PreviewWaitFat)
							throw "PREVIEW_WAIT_ORDINARY_ACTIONS_NOT_PRESERVED";
					}
					if (outcome != null)
'@
    $t=Replace-One $t $a $b
}
if($VerifyAbort){
    $a='					local current=this.Tactical.TurnSequenceBar.getActiveEntity();'
    $b=@'
					local current=this.Tactical.TurnSequenceBar.getActiveEntity();
					local controls=state.Driver.m.Controls, gate=root.CoopTacticalOwnership;
					if (state.Role == "party_A" && gate.m.LastEpoch == "1" &&
						state.Driver.localInput(this.Tactical))
					{
						if (!("PreviewRoundKeyOpened" in state) && this.Time.getRealTimeF() > 0)
						{
							local key={getKey=function(){return 28;},getState=function(){return 0;},getModifier=function(){return 0;}};
							if (!this.isInputLocked())
							{
								this.onKeyInput(key);
								state.PreviewRoundKeyOpened <- true;
							}
						}
						else if (!("PreviewRoundKeyDone" in state) && this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
						{
							this.DialogScreen.onOkPressed();
							if (controls.pending() == null || state.Driver.m.SkipRound != this.Time.getRound())
								throw "PREVIEW_ROUND_KEY_REFUSED";
							state.PreviewRoundKeyDone <- true;
							this.logInfo("COOP_PREVIEW_ROUND_KEY_PASS role="+state.Role);
						}
					}
					local applied=state.Driver.tick(root,this.Tactical,this.Time,this.Const,this.updateCurrentEntity.bindenv(this),
						function(seed){this.Math.seedRandomString(seed);}.bindenv(this));
					if (applied != null && applied.Kind == "turn" && applied.Order.Query.Epoch == "1")
					{
						this.logInfo("COOP_PREVIEW_ROUND_TURN_MATCHED role="+state.Role+" next="+applied.After.Owner);
						throw "PREVIEW_ABORT_FIXTURE";
					}
					this.setInputLocked(!state.Driver.localInput(this.Tactical));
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
    $a='			local localTurn="Driver" in state && state.Driver.localInput(this.Tactical);'
    $b=@'
			if ("PreviewError" in state && !("PreviewAbortClicked" in state) &&
				this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
			{
				state.PreviewAbortClicked <- true;
				this.logInfo("COOP_PREVIEW_ABORT_CONFIRMED role="+state.Role);
				this.DialogScreen.onOkPressed();
				return;
			}
			local localTurn="Driver" in state && state.Driver.localInput(this.Tactical);
'@
    $t=Replace-One $t $a $b
}
if($VerifyKitActions){
    $wf=Join-Path $root 'scripts\states\world_state.nut'
    $world=[IO.File]::ReadAllText($wf).Replace([string][char]13,'')
    $a='				local captureProbe = rm.captureLocal(roster);'
    $b=@'
				local crossbowman=roster.getAll()[2], gear=crossbowman.getItems();
				local backup=gear.getItemAtBagSlot(0);
				if (backup == null || backup.getSlotType() != this.Const.ItemSlot.Mainhand)
					throw "PREVIEW_SWAP_FIXTURE";
				local captureProbe = rm.captureLocal(roster);
'@
    $world=Replace-One $world $a $b
    [IO.File]::WriteAllText($wf,$world)
    $a='							foreach (row in state.Enemies)'
    $b=@'
							local gear=current.getItems();
							local reload=controls.query(current,current,1,null,null);
							if ("PreviewShotByLocal" in state && !("PreviewReloadSent" in state) &&
								controls.proposal("reload",reload,this.Tactical,this.Const) != null)
							{
								this.m.SelectedSkillID="actives.reload_bolt";
								this.executeEntitySkill(current,current.getTile());
								if (controls.pending() == null) throw "PREVIEW_RELOAD_INPUT_REFUSED";
								state.PreviewReloadSent <- true;
								sent=true;
							}
							local backup=gear.getItemAtBagSlot(0);
							if (!sent && state.Role == "party_A" && q.Slot == 3 && !("PreviewSwapSent" in state) && backup != null)
							{
								local swap=controls.query(current,current,1,null,0);
								if (controls.proposal("swap",swap,this.Tactical,this.Const) != null)
								{
									this.m.CharacterScreen.onEquipBagItem([current.getID(),backup.getInstanceID()]);
									if (controls.pending() == null) throw "PREVIEW_SWAP_INPUT_REFUSED";
									state.PreviewSwapSent <- true;
									sent=true;
								}
							}
							foreach (row in sent || !("PreviewHostStabbed" in state) ? [] : state.Enemies)
'@
    $t=Replace-One $t $a $b
    $a='								this.m.SelectedSkillID="actives.shoot_bolt";'
    $b=@'
								if ("PreviewShotByLocal" in state && !("PreviewSwapSent" in state)) continue;
								this.m.SelectedSkillID="actives.shoot_bolt";
'@
    $t=Replace-One $t $a $b
    $a='						local p=outcome.Order.Before, a=outcome.After;'
    $b=@'
						if (outcome.Order.Query.Owner == state.Role) state.PreviewShotByLocal <- true;
						local p=outcome.Order.Before, a=outcome.After;
'@
    $t=Replace-One $t $a $b
    $a='							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
    $b=@'
							local permitted=sent ? [] : ("PreviewHostStabbed" in state ?
								["actives.thrust","actives.chop","actives.slash","actives.stab"] :
								(state.Role == "party_A" && q.Slot == 3 && "PreviewHostKnifeReady" in state ? ["actives.stab"] : []));
							foreach(skill in permitted)
'@
    $t=Replace-One $t $a $b
    $a='					if (outcome != null)'
    $b=@'
					if (outcome != null && outcome.Kind == "swap" && outcome.Order.Query.Owner == "party_A")
						state.PreviewHostKnifeReady <- true;
					if (outcome != null && outcome.Kind == "melee" && outcome.Order.Query.Owner == "party_A" &&
						outcome.Order.Query.Slot == 3 && outcome.Order.Query.Skill == "actives.stab")
					{
						state.PreviewHostStabbed <- true;
						this.logInfo("COOP_PREVIEW_QA_STAB role="+state.Role+" hp="+outcome.After.HP);
					}
					if (outcome != null && (outcome.Kind == "swap" || outcome.Kind == "reload"))
					{
						local q=outcome.Order.Query;
						this.logInfo("COOP_PREVIEW_QA_KIT role="+state.Role+" kind="+outcome.Kind+" owner="+q.Owner+
							" slot="+q.Slot+" ap="+outcome.After.AP);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $a $b
}
if($VerifyTacticalClick){
    $start='					if ("PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical) && mark != null)'
    $new=@'
					if ("PreviewProbeAwake" in state && state.Role == "party_A" &&
						!("PreviewTacticalClickProof" in state) && !("PreviewAwaitTactical" in state))
					{
						state.PreviewAwaitTactical <- true;
						this.logInfo("COOP_PREVIEW_AWAIT_TACTICAL_CLICK role=party_A");
					}
					if ("PreviewProbeAwake" in state && state.Driver.localInput(this.Tactical) && mark != null &&
						(state.Role != "party_A" || "PreviewTacticalClickProof" in state))
'@
    $t=Replace-One $t $start $new
    $a=@'
				this.coopConfirmMoveFromUI(_activeEntity, clicked);
			else this.computeEntityPath(_activeEntity, _mouseEvent);
'@
    $b=@'
			{
				local sent=this.coopConfirmMoveFromUI(_activeEntity, clicked);
				if (sent && "CoopScopedNative" in root &&
					root.CoopScopedNative.Role == "party_A" && "PreviewAwaitTactical" in root.CoopScopedNative &&
					!("PreviewTacticalMouseAccepted" in root.CoopScopedNative))
				{
					root.CoopScopedNative.PreviewTacticalMouseAccepted <- true;
					this.logInfo("COOP_PREVIEW_TACTICAL_MOUSE_ACCEPTED role=party_A");
				}
			}
			else this.computeEntityPath(_activeEntity, _mouseEvent);
'@
    $t=Replace-One $t $a $b
    $a='					if (outcome != null)'
    $b=@'
					if (outcome != null && outcome.Kind == "move" &&
						outcome.Order.Query.Owner == "party_A" && outcome.Order.Query.Epoch == "1" &&
						!("PreviewTacticalClickProof" in state))
					{
						if (state.Role == "party_A" && !("PreviewTacticalMouseAccepted" in state))
							throw "PREVIEW_TACTICAL_MOVE_WITHOUT_MOUSE";
						state.PreviewTacticalClickProof <- true;
						this.logInfo("COOP_PREVIEW_TACTICAL_CLICK_PASS role="+state.Role+" tile="+
							outcome.After.X+","+outcome.After.Y+" ap="+outcome.After.AP+" fat="+outcome.After.Fat);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $a $b
}
if($RequireCasualty){
    $line='                    if (!("PreviewProbeAt" in state)) state.PreviewProbeAt <- this.Time.getRealTimeF();'.Replace('    ',[string][char]9)
    $forced=@'
					if (!("PreviewProbeAt" in state))
					{
						local exercised=false;
						foreach (row in this.m.Scenario.getQARows())
							if (row.Company == "party_B" && row.Slot == 3 && row.Actor.isAlive())
							{
								// Test-only damage baseline; death still requires an actual enemy strike.
								row.Actor.setHitpoints(1);
								exercised=true;
							}
						if (!exercised) throw "INSTALLED_PREVIEW_QA_NO_CASUALTY_CANDIDATE";
						state.PreviewProbeAt <- this.Time.getRealTimeF();
					}
'@
    $t=Replace-One $t $line ($forced.Replace([string][char]13,''))
    $handoff=Join-Path $root 'scripts\coop_scoped_turn_handoff.nut'
    $local=[IO.File]::ReadAllText($handoff).Replace([string][char]13,'')
    $start=@"
        _turnbar.initNextTurn();
        return true;
"@
    $defer=@"
        // During this isolated test, make the first native advance attempt
        // return without consuming its permit, just like a locked animation.
        if (!("QADeferredTurn" in this.m)) this.m.QADeferredTurn <- true;
        else _turnbar.initNextTurn();
        return true;
"@
    $local=Replace-One $local ($start.Replace([string][char]13,'')) ($defer.Replace([string][char]13,''))
    [IO.File]::WriteAllText($handoff,$local)
    $marker='                    if (outcome != null)'.Replace('    ',[string][char]9)
    $proof=@'
					if (outcome != null && outcome.Kind == "turn" &&
						"QADeferredTurn" in state.Driver.m.Controls.m.Turn.m && !("PreviewDeferredTurnProof" in state))
					{
						state.PreviewDeferredTurnProof <- true;
						this.logInfo("COOP_PREVIEW_QA_DEFERRED_TURN role="+state.Role);
					}
					if (outcome != null)
'@
    $t=Replace-One $t $marker ($proof.Replace([string][char]13,''))
}
[IO.File]::WriteAllText($f,$t)

if($VerifyReportedMap){
    $w=Join-Path $root 'scripts\states\world_state.nut'
    $world=[IO.File]::ReadAllText($w).Replace([string][char]13,'')
    $a='		this.coopUpdateMapClockAndCompany(rootCold);'
    $b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		this.coopReportedMapProbe(rootCold);
'@
    $world=Replace-One $world $a $b
    $a='	function coopUpdateMapClockAndCompany( _root )'
    $b=@'
	function coopReportedMapProbe( _root )
	{
		if (!("CoopScopedNative" in _root) || !this.coopLivePreviewWorld(_root)) return;
		local s=_root.CoopScopedNative;
		if (!("ReportQA" in s))
			s.ReportQA <- { At=this.Time.getRealTimeF(), Stage=0, InitialTile=null, Goal=null };
		local p=s.ReportQA;
		if (p.Stage == 5) return;
		if (this.Time.getRealTimeF()-p.At > 28.0) throw "PREVIEW_REPORTED_MAP_QA_TIMEOUT stage="+p.Stage;
		local player=this.getPlayer(), localTile=player.getTile();
		if (p.Stage == 0)
		{
			if (this.Time.getRealTimeF()-p.At < 3.0) return;
			// Give each client an old 2x preference before resuming.
			this.m.LastWorldSpeedMult=2.0;
			if (s.Role == "party_A") this.setNormalTime();
			p.Stage=1;
		}
		if (p.Stage == 1)
		{
			if (_root.coopNativeWorldPauseState() != "RUNNING" || this.isPaused()) return;
			if (this.World.getSpeedMult() != 1.0) throw "PREVIEW_REPORTED_MAP_QA_SPEED";
			local remote=this.m.CoopWorldSync.getRemoteEntity();
			if (remote == null || !remote.isAlive() || remote.getTile() == null) return;
			local near=null, dist=999999999.0;
			foreach(town in this.World.EntityManager.getSettlements())
			{
				local d=player.getDistanceTo(town);
				if (d < dist && town.isEnterable()){near=town;dist=d;}
			}
			if (near == null || !this.enterLocation(near)) throw "PREVIEW_REPORTED_MAP_QA_ENTER";
			p.Stage=2;
			this.logInfo("COOP_PREVIEW_MAP_TOWN_ENTERED role="+s.Role);
			return;
		}
		if (p.Stage == 2)
		{
			if (!this.m.WorldTownScreen.isVisible() || this.m.WorldTownScreen.isAnimating()) return;
			if (!this.m.IsGameAutoPaused) throw "PREVIEW_REPORTED_MAP_QA_TOWN_NOT_PAUSED";
			this.town_screen_main_dialog_module_onLeaveButtonClicked();
			p.Stage=3;
			return;
		}
		if (p.Stage == 3)
		{
			if (this.m.MenuStack.hasBacksteps() || this.m.IsGameAutoPaused || this.isPaused()) return;
			p.InitialTile=localTile.ID;
			local nav=this.World.getNavigator(), opt=nav.createSettings();
			opt.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
			opt.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
			foreach(d in (s.Role == "party_A" ? [[1,0],[0,1]] : [[-1,0],[0,-1]]))
			{
				local x=localTile.Coords.X+d[0], y=localTile.Coords.Y+d[1];
				if (!this.World.isValidTile(x,y)) continue;
				local dest=this.World.getTile(x,y), path=nav.findPath(localTile,dest,opt,0);
				if (path.isEmpty()) continue;
				p.Goal=dest;
				player.setPath(path);
				break;
			}
			if (p.Goal == null) throw "PREVIEW_REPORTED_MAP_QA_PATH";
			p.Stage=4;
			return;
		}
		if (p.Stage == 4 && localTile.ID == p.Goal.ID && localTile.ID != p.InitialTile)
		{
			if (this.World.getSpeedMult() != 1.0 || this.isPaused())
				throw "PREVIEW_REPORTED_MAP_QA_SPEED_AFTER_TOWN";
			local remote=this.m.CoopWorldSync.getRemoteEntity();
			if (remote == null || !remote.isAlive() || remote.getTile() == null) return;
			p.Stage=5;
			this.logInfo("COOP_PREVIEW_REPORTED_MAP_PASS role="+s.Role+" speed=1 movedAfterTown=1 remote=1");
		}
	}

	function coopUpdateMapClockAndCompany( _root )
'@
    $world=Replace-One $world $a $b
    if($VerifyStockContract){
        $a=@'
			if (near == null || !this.enterLocation(near)) throw "PREVIEW_REPORTED_MAP_QA_ENTER";
'@
        $b=@'
			local c=null;
			foreach (contract in this.World.Contracts.getOpenContracts())
			{
				if (contract.getType() != "contract.deliver_item") continue;
				local home=contract.getHome();
				if (home == null || home.isNull() || !home.isEnterable()) continue;
				c=contract; near=home.get(); break;
			}
			if (c == null)
			{
				foreach (town in this.World.EntityManager.getSettlements())
				{
					if (!town.isEnterable() || !town.isDiscovered() || town.isMilitary() ||
						town.getFactions().len() == 0) continue;
					local faction=this.World.FactionManager.getFaction(town.getFactions()[0]);
					if (faction == null || faction.getSettlements().len() == 0 ||
						faction.getSettlements()[0].getID() != town.getID()) continue;
					local employer=faction.getRandomCharacter();
					if (employer == null) continue;
					local trial=this.new("scripts/contracts/contracts/deliver_item_contract");
					trial.setFaction(faction.getID());
					trial.setEmployerID(employer.getID());
					trial.setHome(town);
					trial.setOrigin(town);
					trial.setup();
					if (!trial.isValid()) continue;
					this.World.Contracts.addContract(trial);
					c=trial; near=town;
					break;
				}
			}
			if (c == null) throw "PREVIEW_REPORTED_MAP_QA_NO_NATIVE_COURIER";
			p.Contract <- c;
			p.Clicked <- 0;
			p.LastScreen <- null;
			if (near == null || !this.enterLocation(near)) throw "PREVIEW_REPORTED_MAP_QA_ENTER";
'@
        $world=Replace-One $world $a $b
        $a=@'
			if (!this.m.IsGameAutoPaused) throw "PREVIEW_REPORTED_MAP_QA_TOWN_NOT_PAUSED";
			this.town_screen_main_dialog_module_onLeaveButtonClicked();
			p.Stage=3;
			return;
		}
		if (p.Stage == 3)
'@
        $b=@'
			if (!this.m.IsGameAutoPaused) throw "PREVIEW_REPORTED_MAP_QA_TOWN_NOT_PAUSED";
			this.m.WorldTownScreen.onContractClicked(p.Contract.getID());
			p.Stage=20;
			return;
		}
		if (p.Stage == 20)
		{
			local c=p.Contract;
			if (c.getActiveState() != null && c.getActiveState().ID == "Running")
			{
				if (this.World.Contracts.getActiveContract() != c) throw "PREVIEW_REPORTED_MAP_QA_CONTRACT_NOT_ACTIVE";
				if (this.m.EventScreen.isVisible() || this.m.EventScreen.isAnimating() ||
					!this.m.WorldTownScreen.isVisible() || this.m.WorldTownScreen.isAnimating()) return;
				this.logInfo("COOP_PREVIEW_STOCK_CONTRACT_ACCEPTED role="+s.Role);
				this.town_screen_main_dialog_module_onLeaveButtonClicked();
				p.Stage=3;
				return;
			}
			if (!this.m.EventScreen.isVisible() || this.m.EventScreen.isAnimating()) return;
			local screen=c.m.ActiveScreen;
			if (screen == null || screen.ID == p.LastScreen) return;
			if (["Intro","Task","TaskSouthern","Negotiation","Overview"].find(screen.ID) == null ||
				screen.Options.len() == 0 || p.Clicked >= 5)
				throw "PREVIEW_REPORTED_MAP_QA_UNEXPECTED_CONTRACT_SCREEN "+screen.ID;
			p.LastScreen=screen.ID;
			++p.Clicked;
			this.m.EventScreen.onButtonPressed(0);
			return;
		}
		if (p.Stage == 3)
'@
        $world=Replace-One $world $a $b
    }
    if($RequireMapClick){
        $world=Replace-One $world '-p.At > 28.0)' '-p.At > 400.0)'
        $a=@'
			p.InitialTile=localTile.ID;
			local nav=this.World.getNavigator(), opt=nav.createSettings();
'@
        $b=@'
			p.InitialTile=localTile.ID;
			p.Stage=40;
			this.World.getCamera().moveTo(player);
			this.logInfo("COOP_PREVIEW_AWAIT_MAP_CLICK role="+s.Role);
			return;
		}
		if (p.Stage == 40)
		{
			if (!("NativeMapClick" in p) || localTile.ID == p.InitialTile) return;
			if (this.World.getSpeedMult() != 1.0 || this.isPaused())
				throw "PREVIEW_REPORTED_MAP_QA_SPEED_AFTER_CLICK";
			local remote=this.m.CoopWorldSync.getRemoteEntity();
			if (remote == null || !remote.isAlive() || remote.getTile() == null) return;
			p.Stage=5;
			this.logInfo("COOP_PREVIEW_REPORTED_MAP_PASS role="+s.Role+" speed=1 movedAfterTown=1 remote=1");
			this.logInfo("COOP_PREVIEW_NATIVE_MAP_CLICK_PASS role="+s.Role+" from="+p.InitialTile+" to="+localTile.ID);
			return;
		}
		if (p.Stage == 41)
		{
			local nav=this.World.getNavigator(), opt=nav.createSettings();
'@
        $world=Replace-One $world $a $b
        $a='				local destTile = this.World.worldToTile(dest);'
        $b=@'
				local destTile = this.World.worldToTile(dest);
				local qaRoot=this.getroottable();
				if ("CoopScopedNative" in qaRoot && "ReportQA" in qaRoot.CoopScopedNative)
				{
					local clickProof=qaRoot.CoopScopedNative.ReportQA;
					if (clickProof.Stage == 40 && !("NativeMapClick" in clickProof))
					{
						clickProof.NativeMapClick <- true;
						this.logInfo("COOP_PREVIEW_NATIVE_MOUSE_CLICK role="+qaRoot.CoopScopedNative.Role+" tile="+destTile.X+","+destTile.Y);
					}
				}
'@
        $world=Replace-One $world $a $b
    }
    if($VerifyLocationSafety){
        $a=@'
			local near=null, dist=999999999.0;
'@
        $b=@'
			if (!("GuardTrial" in p))
			{
				local location=null;
				foreach (e in this.World.EntityManager.getLocations())
				{
					if (e != null && !e.isEnterable() && e.isAttackable() && !e.isAlliedWithPlayer())
					{
						location=e;
						break;
					}
				}
				if (location == null || this.enterLocation(location) || this.m.CombatProperties != null)
					throw "PREVIEW_REPORTED_MAP_QA_LOCATION_NOT_BLOCKED";
				p.GuardTrial <- 1;
				p.Stage=50;
				return;
			}
			local near=null, dist=999999999.0;
'@
        $world=Replace-One $world $a $b
        $a=@'
		if (p.Stage == 2)
'@
        $b=@'
		if (p.Stage == 50)
		{
			if (this.DialogScreen.isAnimating() || !this.DialogScreen.isVisible()) return;
			this.DialogScreen.onOkPressed();
			p.Stage=51;
			return;
		}
		if (p.Stage == 51)
		{
			if (this.m.MenuStack.hasBacksteps() || this.isPaused() || this.isInLoadingScreen() ||
				this.m.WorldScreen.isAnimating() || !this.m.WorldScreen.isVisible()) return;
			local cam=this.World.getCamera();
			p.ZoomStart <- cam.Zoom;
			p.ZoomAt <- this.Time.getRealTimeF();
			local direction=p.ZoomStart > 2.0 ? 3 : 4;
			local wheel={getID=function(){return 7;},getState=function(){return direction;}};
			if (!this.onMouseInput(wheel)) throw "PREVIEW_REPORTED_MAP_QA_ZOOM_INPUT_NOT_HANDLED";
			p.ZoomImmediate <- cam.Zoom;
			p.Stage=52;
			return;
		}
		if (p.Stage == 52)
		{
			if (this.Time.getRealTimeF()-p.ZoomAt < 0.6) return;
			local zoomNow=this.World.getCamera().Zoom;
			if (this.Math.absf(zoomNow-p.ZoomStart) < 0.05)
			{
				p.Stage=5;
				throw "PREVIEW_REPORTED_MAP_QA_ZOOM_UNCHANGED "+p.ZoomStart+" -> "+p.ZoomImmediate+" -> "+zoomNow;
			}
			this.logInfo("COOP_PREVIEW_LOCATION_AND_MAP_ZOOM_PASS role="+s.Role);
			p.Stage=1;
			return;
		}
		if (p.Stage == 2)
'@
        $world=Replace-One $world $a $b
        $a=@'
		if (p.Stage == 4 && localTile.ID == p.Goal.ID && localTile.ID != p.InitialTile)
'@
        $b=@'
		if (p.Stage == 4)
		{
			local marker=this.m.CoopWorldSync.getRemoteEntity();
			if (marker != null && marker.isAlive() && marker.m.RemoteAnimation != null)
			{
				local a=marker.m.RemoteAnimation, pos=marker.getPos();
				if (!("MotionSeen" in p) && (pos.X != a.From.X || pos.Y != a.From.Y) &&
					(pos.X != a.To.X || pos.Y != a.To.Y))
				{
					p.MotionSeen <- true;
					this.logInfo("COOP_PREVIEW_REMOTE_SMOOTH_PASS role="+s.Role);
				}
			}
			if (!("MotionSeen" in p)) return;
		}
		if (p.Stage == 4 && localTile.ID == p.Goal.ID && localTile.ID != p.InitialTile)
'@
        $world=Replace-One $world $a $b
    }
    [IO.File]::WriteAllText($w,$world)
}