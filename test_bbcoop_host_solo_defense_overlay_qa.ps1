[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$ClockPilot,[switch]$RetreatMovement,[switch]$ReceiptPilot,[switch]$ExpireOnly,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role may receive this solo-defense pilot.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected solo-defense overlay path'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing stock solo-defense seam: $a"}
    $s.Replace($a,$b)
}
$world=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$tactical=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
$module=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_host_solo_defense.nut')
$mine=Join-Path $r.FullName 'scripts\coop_host_solo_defense.nut'
Plain $world;Plain $tactical;Plain $module
if(Test-Path -LiteralPath $mine){throw 'The solo-defense module must be a fresh role file.'}
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tactical.FullName).Replace([string][char]13,'')
$a='            rootCold.CoopHostDefenseAdapter <- {'
$b=@'
            local solo=this.new("scripts/coop_host_solo_defense");
            if(!solo.configure(this,rootCold,world,clock,catalog)) throw "BB_COOP_HOST_SOLO_DEFENSE_SETUP";
            rootCold.CoopHostDefenseAdapter <- solo;
            if(false) rootCold.CoopHostDefenseAdapter <- {
'@
$w=One $w $a $b
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if("CoopHostDefenseAdapter" in rootCold && rootCold.coopNativeLocalPartyId()=="party_A")
        {
            local solo=rootCold.CoopHostDefenseAdapter;
            if(solo.m.Phase=="PENDING")
            {
                local qaNow=this.Time.getRealTimeF();
                if(!("CoopHostDefenseDialogNext" in rootCold)) rootCold.CoopHostDefenseDialogNext <- 0.0;
                if(qaNow>=rootCold.CoopHostDefenseDialogNext)
                {
                    rootCold.CoopHostDefenseDialogNext=qaNow+2.0;
                    local lease=solo.m.Detector.m.Lease;
                    this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_DIALOG_STATE visible="+this.m.CombatDialog.isVisible()+
                        " animating="+this.m.CombatDialog.isAnimating()+" loading="+this.isInLoadingScreen()+
                        " clicked="+("CoopHostSoloDefenseEngaged" in rootCold)+
                        " leaseLeft="+(lease==null ? -1 : lease.Until-qaNow));
                }
            }
            if(solo.expireDialog())
            {
                if("CoopHostSoloDefenseEngaged" in rootCold) delete rootCold.CoopHostSoloDefenseEngaged;
                if("CoopHostDefenseDialogNext" in rootCold) delete rootCold.CoopHostDefenseDialogNext;
            }
            if(solo.m.Phase=="PENDING" && this.m.CombatDialog.isVisible() &&
                !this.m.CombatDialog.isAnimating() && !("CoopHostSoloDefenseEngaged" in rootCold))
            {
                rootCold.CoopHostSoloDefenseEngaged<-true;
                this.combat_dialog_module_onEngagePressed();
            }
        }
'@
# Insert before the contact observer, which follows this same line.
$w=One $w $a $b
$a=@'
	function startCombat( _pos )
	{
		local properties = this.getLocalCombatProperties(_pos);
'@
$b=@'
	function startCombat( _pos )
	{
        local root=this.getroottable();
        local solo="CoopHostDefenseAdapter" in root && root.CoopHostDefenseAdapter.m.Phase=="PENDING" ?
            root.CoopHostDefenseAdapter:null;
        if(solo!=null && !solo.start(_pos)) return false;
		local properties = this.getLocalCombatProperties(_pos);
        if(solo!=null && (properties.Entities.len()==0 || properties.Parties.len()!=1 ||
            properties.Parties[0].getID()!=solo.m.Fight.NPC.getID()))
            throw "BB_COOP_HOST_SOLO_DEFENSE_UNVERIFIED_NATIVE_SCENE";
'@
$w=One $w $a $b
$oldLoad=@'
					this.startCombat(this.m.EngageCombatPos);
'@
$newLoad=@'
                    local qaRoot=this.getroottable();
                    local qaPending="CoopHostDefenseAdapter" in qaRoot &&
                        qaRoot.CoopHostDefenseAdapter.m.Phase=="PENDING";
                    local qaResult=this.startCombat(this.m.EngageCombatPos);
                    if(qaPending && qaResult==false)
                    {
                        this.combat_dialog_module_onCancelPressed();
                        this.LoadingScreen.hide();
                        this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_REFUSED_RETURNED_TO_WORLD");
                        return;
                    }
'@
$w=One $w $oldLoad $newLoad
$a=@'
		this.autosave();
		this.m.LastWorldSpeedMult = 1.0;
'@
$b=@'
        if(solo==null) this.autosave();
		this.m.LastWorldSpeedMult = 1.0;
'@
$w=One $w $a $b
$a=@'
		this.Tactical.setActive(false);
		this.onCombatFinished();
'@
$b=@'
        local root=this.getroottable();
        local nativeRetreat="CoopHostDefenseAdapter" in root &&
            root.CoopHostDefenseAdapter.m.Phase=="COMBAT" &&
            this.Tactical.Entities.getCombatResult()==this.Const.Tactical.CombatResult.PlayerRetreated;
		this.Tactical.setActive(false);
		this.onCombatFinished();
        if("CoopHostDefenseAdapter" in root && root.CoopHostDefenseAdapter.m.Phase=="COMBAT" &&
            !root.CoopHostDefenseAdapter.settle(nativeRetreat))
            throw "BB_COOP_HOST_SOLO_DEFENSE_SETTLEMENT_REFUSED";
'@
$w=One $w $a $b
$a=@'
	function onUpdate()
	{
'@
$b=@'
	function onUpdate()
	{
        local rootSolo=this.getroottable();
        if("CoopHostDefenseAdapter" in rootSolo && rootSolo.CoopHostDefenseAdapter.m.Phase=="COMBAT")
        {
            rootSolo.CoopHostDefenseAdapter.pulse(this.Time.getRealTimeF());
            local armed="CoopHostSoloDefenseRetreatAt" in rootSolo;
            if(armed && !("CoopHostSoloDefenseChecked" in rootSolo) && this.Time.getRealTimeF()>=rootSolo.CoopHostSoloDefenseRetreatAt)
            {
                rootSolo.CoopHostSoloDefenseChecked<-true;
                this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_FLEE_CHECK load="+this.isInLoadingScreen()+
                    " back="+this.m.MenuStack.hasBacksteps()+" prohibited="+this.m.StrategicProperties.IsFleeingProhibited);
            }
            if(armed && !("CoopHostSoloDefenseFleePrompt" in rootSolo) &&
                this.Time.getRealTimeF()>=rootSolo.CoopHostSoloDefenseRetreatAt &&
                !this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() && !this.m.IsEnemyRetreatDialogShown)
            {
                if(this.topbar_options_onFleeButtonClicked())
                    rootSolo.CoopHostSoloDefenseFleePrompt<-true;
            }
            if("CoopHostSoloDefenseFleePrompt" in rootSolo && !("CoopHostSoloDefenseFleePressed" in rootSolo) &&
                !this.m.IsEnemyRetreatDialogShown && this.m.TacticalDialogScreen.isVisible() && !this.m.TacticalDialogScreen.isAnimating())
            {
                rootSolo.CoopHostSoloDefenseFleePressed<-true;
                this.tactical_flee_screen_onFleePressed();
                this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_FLEE order=stock");
            }
            if(this.m.TacticalCombatResultScreen.isVisible() && !this.m.TacticalCombatResultScreen.isAnimating() &&
                !("CoopHostSoloDefenseResultLeft" in rootSolo))
            {
                local retreated=this.Tactical.Entities.getCombatResult()==this.Const.Tactical.CombatResult.PlayerRetreated;
                this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_RESULT retreat="+retreated);
                if(retreated)
                {
                    rootSolo.CoopHostSoloDefenseResultLeft<-true;
                    this.tactical_combat_result_screen_onLeavePressed();
                }
            }
            if(this.Tactical.isActive() && this.Tactical.TurnSequenceBar.getActiveEntity()!=null &&
                !("CoopHostSoloDefenseArenaReady" in rootSolo))
            {
                rootSolo.CoopHostSoloDefenseArenaReady<-true;
                rootSolo.CoopHostSoloDefenseRetreatAt<-this.Time.getRealTimeF()+12.0;
                this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_STOCK_TACTICAL_RUNNING role=party_A");
            }
        }
'@
$t=One $t $a $b
if($ExpireOnly){
    $w=One $w '            if(solo.m.Phase=="PENDING" && this.m.CombatDialog.isVisible() &&' '            if(false && solo.m.Phase=="PENDING" && this.m.CombatDialog.isVisible() &&'
}
if($ClockPilot){
    $w=One $w '            local solo=this.new("scripts/coop_host_solo_defense");' @'
            rootCold.CoopHostSoloClockProbe <- true;
            local solo=this.new("scripts/coop_host_solo_defense");
'@
    $pace='(!paused && !this.m.IsGameAutoPaused && this.World.getSpeedMult() != 1.0)'
    $pacing=@'
(!paused && !this.m.IsGameAutoPaused && this.World.getSpeedMult() != 1.0 &&
                    (!("CoopHostDefenseAdapter" in _root) || _root.CoopHostDefenseAdapter.m.WorldClock==null ||
                        _root.CoopHostDefenseAdapter.m.WorldClock.m.Debt==null))
'@
    $w=One $w $pace $pacing
    $asset='			rootCold.CoopResourceObservationQA.before(this,rootCold,this.World,this.Time);'
    $step=@'
            if("CoopHostDefenseAdapter" in rootCold && rootCold.coopNativeLocalPartyId()=="party_A")
                rootCold.CoopHostDefenseAdapter.worldStep();
			rootCold.CoopResourceObservationQA.before(this,rootCold,this.World,this.Time);
'@
    $w=One $w $asset $step
    $clockSrc=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_solo_world_clock.nut')
    Plain $clockSrc
    $clockDst=Join-Path $r.FullName 'scripts\coop_solo_world_clock.nut'
    if(Test-Path -LiteralPath $clockDst){throw 'Fresh clock pilot expected'}
    if(!$DryRun){[IO.File]::Copy($clockSrc.FullName,$clockDst,$false)}
}
if($RetreatMovement){
    $seam='		this.coopUpdateMapClockAndCompany(rootCold);'
    $spawn=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if("CoopHostDefenseAdapter" in rootCold && rootCold.coopNativeLocalPartyId()=="party_A" &&
            this.isVisible() && !this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() &&
            rootCold.coopNativeWorldPauseState()=="RUNNING")
        {
            local solo=rootCold.CoopHostDefenseAdapter, grace=solo.m.RetreatGrace;
            if(grace!=null && !("CoopRetreatWalkQA" in rootCold))
            {
                local player=this.World.State.getPlayer(), npc=this.World.getEntityByID(grace.Npc),
                    from=player.getTile(), goal=null, click=null;
                if(npc!=null && npc.isAlive())
                {
                    local source=npc.getTile(), w=this.World, cam=w.getCamera(), v=this.Settings.getVideoMode();
                    local nav=w.getNavigator(), options=nav.createSettings();
                    options.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
                    options.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
                    foreach(d in [4,3,2,5])
                    {
                        for(local y=(v.Height*0.20).tointeger();y<(v.Height*0.73).tointeger() && goal==null;y+=26)
                        for(local x=(v.Width*0.2).tointeger();x<(v.Width*0.79).tointeger();x+=26)
                        {
                            local pos=cam.screenToWorld(x,y), xy=w.worldToTile(pos);
                            if(!w.isValidTile(xy.X,xy.Y)) continue;
                            local tile=w.getTile(xy);
                            if(tile==null || !tile.IsDiscovered || tile.IsOccupied || from.getDistanceTo(tile)!=d ||
                                tile.Type==this.Const.World.TerrainType.Ocean ||
                                tile.getDistanceTo(source)<=from.getDistanceTo(source) ||
                                w.getAllEntitiesAndOneLocationAtPos(pos,1.0).len()!=0) continue;
                            local route=nav.findPath(from,tile,options,0);
                            if(route==null || route.isEmpty()) continue;
                            goal=tile;click={X=x,Y=y,getID=function(){return 1;},getState=function(){return 1;},
                                getX=function(){return this.X;},getY=function(){return this.Y;}};break;
                        }
                        if(goal!=null) break;
                    }
                }
                rootCold.CoopRetreatWalkQA <- {Goal=goal,Arrived=false};
                if(click!=null)
                {
                    this.onMouseInput(click);
                    this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_RETREAT_STOCK_CLICK target="+goal.Coords.X+","+goal.Coords.Y);
                    this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_RETREAT_MOVE_STARTED");
                }
                else this.logWarning("BB_COOP_HOST_SOLO_DEFENSE_RETREAT_MOVE_NO_ROUTE");
            }
            if("CoopRetreatWalkQA" in rootCold && !rootCold.CoopRetreatWalkQA.Arrived &&
                rootCold.CoopRetreatWalkQA.Goal!=null &&
                this.World.State.getPlayer().getTile().isSameTileAs(rootCold.CoopRetreatWalkQA.Goal))
            {
                rootCold.CoopRetreatWalkQA.Arrived=true;
                this.logInfo("BB_COOP_HOST_SOLO_DEFENSE_RETREAT_MOVE_ARRIVED");
            }
        }
'@
    $w=One $w $seam $spawn
}
$receiptUseOld='        local nativeRetreat="CoopHostDefenseAdapter" in root &&
            root.CoopHostDefenseAdapter.m.Phase=="COMBAT" &&
            this.Tactical.Entities.getCombatResult()==this.Const.Tactical.CombatResult.PlayerRetreated;'
$receiptUseNew='        local nativeRetreat="CoopHostDefenseAdapter" in root &&
            root.CoopHostDefenseAdapter.m.Phase=="COMBAT" &&
            this.Tactical.Entities.getCombatResult()==this.Const.Tactical.CombatResult.PlayerRetreated;
        local soloReceiptScope="CoopHostDefenseAdapter" in root &&
            root.CoopHostDefenseAdapter.m.Phase=="COMBAT" && "CoopSoloResultPilot" in root;
        local settledBefore=soloReceiptScope ? this.World.Statistics.getFlags().getAsInt("LastCombatID"):null;
        local nativeEnd=soloReceiptScope ? this.Tactical.Entities.getCombatResult():0;'
$receiptSettleOld='        if("CoopHostDefenseAdapter" in root && root.CoopHostDefenseAdapter.m.Phase=="COMBAT" &&
            !root.CoopHostDefenseAdapter.settle(nativeRetreat))
            throw "BB_COOP_HOST_SOLO_DEFENSE_SETTLEMENT_REFUSED";'
$receiptSettleNew='        if("CoopHostDefenseAdapter" in root && root.CoopHostDefenseAdapter.m.Phase=="COMBAT")
        {
            local solo=root.CoopHostDefenseAdapter, ticket=solo.m.Fight.Ticket,
                id=ticket.Id, opponent=ticket.Order.Opponent, now=this.Time.getRealTimeF(), captured=false;
            if(soloReceiptScope && this.World.Statistics.getFlags().getAsInt("LastCombatID")==settledBefore+1)
            {
                local outcomes=this.Const.Tactical.CombatResult,
                    end=nativeEnd==outcomes.PlayerRetreated?"retreat":
                        (nativeEnd==outcomes.EnemyDestroyed || nativeEnd==outcomes.EnemyRetreated)?"win":null;
                if(end!=null)
                {
                    local v=this.World.Assets, cal=this.World.getTime(), tile=this.getPlayer().getTile(),
                        coords=tile.Coords, head=this.Const.BodyPart.Head, body=this.Const.BodyPart.Body;
                    local snapshot={Day=cal.Days.tointeger(),Hour=cal.Hours.tointeger(),Crowns=v.getMoney().tointeger(),
                        Medicine=v.getMedicine().tointeger(),Tools=v.getArmorParts().tointeger(),Ammo=v.getAmmo().tointeger(),
                        Position=coords.X+","+coords.Y};
                    local rows=[];
                    foreach(bro in this.World.getPlayerRoster().getAll())
                        if(bro!=null && bro.isAlive()) rows.push({ID=bro.getID(),HP=bro.getHitpoints().tointeger(),
                            Head=bro.getArmor(head).tointeger(),Body=bro.getArmor(body).tointeger()});
                    captured=root.CoopSoloResultPilot.capture(id,opponent,end,snapshot,rows,now);
                    if(captured) this.logInfo("BB_COOP_SOLO_RESULT_NATIVE_CAPTURE scope="+id+" outcome="+end);
                    else this.logWarning("BB_COOP_SOLO_RESULT_PILOT_REFUSED scope="+id);
                }
            }
            local settled=solo.settle(nativeRetreat);
            if(captured && !root.CoopSoloResultPilot.completed(id,opponent,settled,now))
                this.logWarning("BB_COOP_SOLO_RESULT_RELAY_REFUSED scope="+id);
            if(!settled) throw "BB_COOP_HOST_SOLO_DEFENSE_SETTLEMENT_REFUSED";
        }'
if($ReceiptPilot){
    if(!$ClockPilot -or !$RetreatMovement){throw 'Receipts require the observed stock solo-retreat campaign path'}
    $w=One $w $receiptUseOld $receiptUseNew
    $w=One $w $receiptSettleOld $receiptSettleNew
    $line='		this.coopUpdateMapClockAndCompany(rootCold);'
    $hook=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(rootCold.coopNativePeerLink()=="LIVE" && rootCold.coopNativeWorldPhase()=="WORLD" &&
            this.isVisible() && !this.isInLoadingScreen())
        {
            if(!("CoopSoloResultPilot" in rootCold))
            {
                if(!("CoopLiveApplicationMux" in rootCold))
                {
                    local mux=this.new("scripts/coop_live_application_mux");
                    if(mux.configure(rootCold)) rootCold.CoopLiveApplicationMux <- mux;
                }
                if("CoopLiveApplicationMux" in rootCold)
                {
                    local pilot=this.new("scripts/coop_solo_result_runtime");
                    if(pilot.configure(rootCold,rootCold.CoopLiveApplicationMux))
                        rootCold.CoopSoloResultPilot <- pilot;
                }
            }
            if("CoopSoloResultPilot" in rootCold)
            {
                local confirmed=rootCold.CoopSoloResultPilot.step(this.Time.getRealTimeF());
                if(confirmed!=null)
                    this.logInfo("BB_COOP_SOLO_RESULT_PEER_CONFIRMED role="+rootCold.coopNativeLocalPartyId()+" "+confirmed);
            }
        }
'@
    $w=One $w $line $hook
    $receiptCopies=@{}
    foreach($name in @('coop_solo_result_runtime','coop_solo_terminal_projection','coop_solo_result_checkpoint',
                        'coop_solo_outcome_relay','coop_solo_outcome_observer','coop_live_application_mux')){
        $from=Get-Item -LiteralPath (Join-Path $PSScriptRoot ("src\scripts\$name.nut"));Plain $from
        $to=Join-Path $r.FullName ("scripts\$name.nut")
        if(Test-Path -LiteralPath $to){
            Plain (Get-Item -LiteralPath $to)
            if($name -cne 'coop_live_application_mux' -or
               (Get-FileHash -LiteralPath $to).Hash -cne (Get-FileHash -LiteralPath $from.FullName).Hash){
                throw "Unexpected solo receipt overlay input $name"
            }
        }
        else{$receiptCopies[$to]=$from.FullName}
    }
    if(!$DryRun){foreach($to in $receiptCopies.Keys){[IO.File]::Copy($receiptCopies[$to],$to,$false)}}
}
if($DryRun){'BB_COOP_HOST_SOLO_DEFENSE_OVERLAY_DRY=PASS no_write';return}
[IO.File]::Copy($module.FullName,$mine,$false)
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($tactical.FullName,$t)
'BB_COOP_HOST_SOLO_DEFENSE_OVERLAY_STAGE=PASS test_only'