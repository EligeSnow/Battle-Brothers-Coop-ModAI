[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated role may run the neutral stock scene prototype.'
}
function Plain($p){
    for($i=$p;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected neutral scene fixture'}
    }
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact neutral scene seam: $a"}
    $s.Replace($a,$b)
}
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$t=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
Plain $w;Plain $t
$ws=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
$ts=[IO.File]::ReadAllText($t.FullName).Replace([string][char]13,'')
$copies=@{}
foreach($name in @('coop_neutral_world_attack_nomination','coop_neutral_field_consent',
    'coop_neutral_field_scene_plan','coop_neutral_solo_preview')){
    $source=Get-Item -LiteralPath (Join-Path $PSScriptRoot ("src\scripts\$name.nut")); Plain $source
    $dst=Join-Path $r.FullName ("scripts\$name.nut")
    if(Test-Path -LiteralPath $dst){throw 'Fresh neutral prototype expected'}
    $copies[$dst]=[IO.File]::ReadAllBytes($source.FullName)
}
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
           rootCold.coopNativeLocalPartyId()=="party_B" && rootCold.coopNativePeerLink()=="LIVE" &&
           rootCold.coopNativeWorldPauseState()=="RUNNING" && !this.m.MenuStack.hasBacksteps() &&
           !("CoopNeutralGuestWalkQA" in rootCold))
        {
            local walker=this.getPlayer(), own=walker.getTile(), nav=this.World.getNavigator(), route=null, end=null;
            local settings=nav.createSettings();
            settings.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
            settings.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
            for(local step=4;step<=7 && route==null;++step)
            {
                if(!this.World.isValidTile(own.Coords.X-step,own.Coords.Y)) continue;
                local candidate=this.World.getTile(own.Coords.X-step,own.Coords.Y);
                local attempt=nav.findPath(own,candidate,settings,0);
                if(attempt!=null && !attempt.isEmpty()){route=attempt;end=candidate;}
            }
            rootCold.CoopNeutralGuestWalkQA <- {Tile=end,Done=false};
            if(route==null) this.logError("BB_COOP_NEUTRAL_SOLO_GUEST_ROUTE_NOT_FOUND");
            else walker.setPath(route);
        }
        if("CoopNeutralGuestWalkQA" in rootCold && this.coopLivePreviewWorld(rootCold) &&
           rootCold.coopNativeLocalPartyId()=="party_B" && rootCold.coopNativePeerLink()=="LIVE")
        {
            local g=rootCold.CoopNeutralGuestWalkQA, own=this.getPlayer().getTile(),
                remote=this.m.CoopWorldSync.getRemoteEntity();
            local hostTile=remote==null?null:remote.getTile();
            if(!g.Done && hostTile!=null && own.getDistanceTo(hostTile)>2)
            {
                g.Done=true;
                this.logInfo("BB_COOP_NEUTRAL_SOLO_GUEST_OUTSIDE_SUPPORT_RANGE");
            }
            if(g.Tile!=null && !("Arrived" in g) && own.ID==g.Tile.ID)
            {
                g.Arrived<-true;
                this.logInfo("BB_COOP_NEUTRAL_SOLO_GUEST_ROUTE_COMPLETED");
            }
        }
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            rootCold.coopNativeLocalPartyId()=="party_A" && rootCold.coopNativePeerLink()=="LIVE" &&
            rootCold.coopNativeWorldPauseState()=="RUNNING" && !this.m.MenuStack.hasBacksteps() &&
            !("CoopNeutralSoloQA" in rootCold))
        {
            local f=null, player=this.getPlayer();
            foreach(fr in this.World.FactionManager.getFactions())
                if(fr!=null && fr.getType()==this.Const.FactionType.NobleHouse &&
                    this.World.FactionManager.isAlliedWithPlayer(fr.getID())) {f=fr;break;}
            if(f==null) throw "BB_COOP_NEUTRAL_SOLO_TEST_NO_ALLIED_NOBLE";
            local foot=this.Const.World.Spawn.Troops.Footman, template=[{Cost=40,MovementSpeedMult=1.0,
                VisibilityMult=1.0,VisionMult=1.0,Body="figure_noble_01",Troops=[{Type=foot,Num=2}]}];
            local npc=f.spawnEntity(player.getTile(),"QA neutral patrol",false,template,40);
            if(npc==null) throw "BB_COOP_NEUTRAL_SOLO_TEST_NO_PARTY";
            npc.setDiscovered(true);
            npc.setFootprintType(this.Const.World.FootprintsType.Nobles);
            npc.getFlags().set("IsRandomlySpawned",true);
            npc.getController().getBehavior(this.Const.World.AI.Behavior.ID.Attack).setEnabled(false);
            npc.setPath(null);
            npc.setDestination(null);
            npc.stun(20.0); // noninteractive QA party only
            local nav=this.new("scripts/coop_neutral_solo_preview");
            if(!nav.configure(rootCold,this,this.World,this.Time,{Footman=foot})) throw "BB_COOP_NEUTRAL_SOLO_TEST_BAD_ADAPTER";
            rootCold.CoopNeutralSoloQA <- {Driver=nav,NPC=npc,At=this.Time.getRealTimeF(),Stage=0,ApproachChanges=0};
        }
        if("CoopNeutralSoloQA" in rootCold && rootCold.coopNativeLocalPartyId()=="party_A")
        {
            local q=rootCold.CoopNeutralSoloQA, pending=q.Driver.m.Pending;
            if((q.Stage==0 || q.Stage==2) && this.Time.getRealTimeF()>=q.At+1.0 &&
                this.isVisible() && !this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() &&
                q.Driver.otherIsFar(this.getPlayer(),q.NPC.getTile()))
            {
                local localParty=this.getPlayer(), distance=localParty.getDistanceTo(q.NPC);
                if(distance>this.Const.World.CombatSettings.CombatPlayerDistance)
                {
                    local now=this.Time.getRealTimeF(), first=!("ApproachNext" in q);
                    if(first || now>=q.ApproachNext)
                    {
                        if(first) q.ApproachNext<-now+2.25;
                        else q.ApproachNext=now+2.25;
                        local from=localParty.getTile(), into=q.NPC.getTile();
                        this.m.AutoEnterLocation=null;
                        this.m.AutoAttack=null;
                        if(from.ID==into.ID || distance<=this.Const.World.MovementSettings.PlayerDirectMoveRadius)
                        {
                            localParty.setPath(null);
                            localParty.setDestination(q.NPC.getPos());
                        }
                        else
                        {
                            local nav=this.World.getNavigator(), s=nav.createSettings();
                            s.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
                            s.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
                            local path=nav.findPath(from,into,s,0);
                            if(path!=null && !path.isEmpty()) localParty.setPath(path);
                        }
                        if(first) this.logInfo("BB_COOP_NEUTRAL_SOLO_QA_APPROACH distance="+distance);
                        else if(q.ApproachChanges<3)
                            this.logInfo("BB_COOP_NEUTRAL_SOLO_QA_REPLAN distance="+distance+
                                " from="+from.Coords.X+","+from.Coords.Y+" to="+into.Coords.X+","+into.Coords.Y);
                        ++q.ApproachChanges;
                    }
                }
                else
                {
                localParty.setPath(null);
                localParty.setDestination(null);
                local before=this.m.IsForcingAttack, mouse={function getState(){return 1;}}, oldStage=q.Stage;
                q.Stage=-1; // stop after first failure; no per-frame exceptions
                this.m.IsForcingAttack=true;
                try
                {
                    local picked=this.coopConfirmNeutralFromMap(mouse,q.NPC);
                    if(!picked) throw "BB_COOP_NEUTRAL_SOLO_TEST_CLICK_REFUSED";
                    q.Stage=oldStage+1;
                }
                catch(e)
                {
                    this.logError("BB_COOP_NEUTRAL_SOLO_TEST_CLICK_FAILED "+e);
                }
                this.m.IsForcingAttack=before;
                }
            }
            else if((q.Stage==1 || q.Stage==3) && pending!=null && pending.Phase=="PREVIEW" &&
                this.m.CombatDialog.isVisible() && !this.m.CombatDialog.isAnimating())
            {
                local oldStage=q.Stage;
                q.Stage=-1;
                if(oldStage==1)
                {
                    local old=pending.Draft.LocalFaction.getPlayerRelation();
                    this.combat_dialog_module_onCancelPressed();
                    if(pending.Draft.LocalFaction.getPlayerRelation()!=old)
                        throw "BB_COOP_NEUTRAL_SOLO_TEST_DECLINE_CHANGED_REPUTATION";
                }
                else this.combat_dialog_module_onEngagePressed();
                q.At=this.Time.getRealTimeF();
                q.Stage=oldStage+1;
            }
        }
'@
$ws=One $ws $a $b
$a='						if (entity.isParty())'
$b=@'
                        if (forceAttack && !isEscorting && entity.isParty() && entity.isAlliedWith(this.m.Player) &&
                            "CoopNeutralSoloQA" in this.getroottable())
                        {
                            this.coopConfirmNeutralFromMap(_mouse,entity);
                            return true;
                        }
						if (entity.isParty())
'@
# The attach seam is the actual clicked world entity, before the native penalty.
$ws=One $ws $a $b
$a='	function combat_dialog_module_onEngagePressed()'
$b=@'
    function coopConfirmNeutralFromMap( _mouse,_entity )
    {
        local rt=this.getroottable();
        if("CoopNeutralSoloQA" in rt && this.m.IsForcingAttack && _entity==rt.CoopNeutralSoloQA.NPC)
            return rt.CoopNeutralSoloQA.Driver.select(_mouse,_entity);
        return false;
    }

	function combat_dialog_module_onEngagePressed()
'@
$ws=One $ws $a $b
$a=@'
	function combat_dialog_module_onEngagePressed()
	{
		this.LoadingScreen.show();
'@
$b=@'
	function combat_dialog_module_onEngagePressed()
	{
        local rt=this.getroottable();
        local neutral="CoopNeutralSoloQA" in rt ? rt.CoopNeutralSoloQA.Driver : null;
        if(neutral!=null && neutral.m.Pending!=null && this.m.CombatProperties==neutral.m.Pending.Draft.Props &&
            !neutral.beforeLaunch())
        {
            this.logWarning("BB_COOP_NEUTRAL_SOLO_SCENE_ADMISSION_REJECTED standby");
            this.combat_dialog_module_onCancelPressed();
            return false;
        }
		this.LoadingScreen.show();
'@
$ws=One $ws $a $b
$a=@'
	function combat_dialog_module_onCancelPressed()
	{
'@
$b=@'
	function combat_dialog_module_onCancelPressed()
	{
        local rt=this.getroottable();
        if("CoopNeutralSoloQA" in rt && rt.CoopNeutralSoloQA.Driver.m.Pending!=null)
            rt.CoopNeutralSoloQA.Driver.cancelPreview();
'@
$ws=One $ws $a $b
$a=@'
		else
		{
			if (this.m.CombatProperties == null)
			{
				return false;
			}

			if (this.m.CombatSeed == 0)
'@
$b=@'
		else
		{
			if (this.m.CombatProperties == null)
			{
				return false;
			}
            local rt=this.getroottable();
            local neutral="CoopNeutralSoloQA" in rt ? rt.CoopNeutralSoloQA.Driver : null;
            local neutralOwn=neutral!=null && neutral.m.Pending!=null &&
                this.m.CombatProperties==neutral.m.Pending.Draft.Props;
            if(neutralOwn && neutral.m.Pending.Phase!="LOADING")
                return false; // the exact stock confirm must admit before showing loading

			if (this.m.CombatSeed == 0)
'@
$ws=One $ws $a $b
$a=@'
			this.autosave();

			if (this.Settings.getGameplaySettings().RestoreEquipment)
'@
$b=@'
			if(!neutralOwn) this.autosave();

			if (this.Settings.getGameplaySettings().RestoreEquipment)
'@
$ws=One $ws $a $b
$a=@'
		this.Tactical.setActive(false);
		this.onCombatFinished();
'@
$b=@'
		this.Tactical.setActive(false);
		this.onCombatFinished();
        local rt=this.getroottable();
        if("CoopNeutralSoloQA" in rt)
        {
            local driver=rt.CoopNeutralSoloQA.Driver, p=driver.m.Pending;
            if(p!=null && p.Phase=="COMBAT" && !driver.settle())
                throw "BB_COOP_NEUTRAL_SOLO_SCENE_SETTLE_REJECTED";
        }
'@
$ws=One $ws $a $b
$a=@'
	function onUpdate()
	{
'@
$b=@'
	function onUpdate()
	{
        local rt=this.getroottable();
        if("CoopNeutralSoloQA" in rt)
        {
            local driver=rt.CoopNeutralSoloQA.Driver, p=driver.m.Pending;
            if(p!=null && p.Phase=="LOADING" && this.Tactical.isActive() &&
                this.Tactical.TurnSequenceBar.getActiveEntity()!=null && !driver.afterReady(this.Tactical))
                throw "BB_COOP_NEUTRAL_SOLO_ACTUAL_SCENE_NOT_HOSTILE";
            if(p!=null && p.Phase=="COMBAT")
            {
                rt.coopNativePeerLink();
                local q=rt.CoopNeutralSoloQA;
                if(!("EscapeAt" in q)) q.EscapeAt<-this.Time.getRealTimeF()+12.0;
                if(this.Time.getRealTimeF()>=q.EscapeAt && !("EscapePrompt" in q) &&
                    !this.isInLoadingScreen() && !this.m.MenuStack.hasBacksteps() && !this.m.IsEnemyRetreatDialogShown &&
                    this.topbar_options_onFleeButtonClicked())
                    q.EscapePrompt<-true;
                if("EscapePrompt" in q && !("EscapeOrder" in q) && !this.m.IsEnemyRetreatDialogShown &&
                    this.m.TacticalDialogScreen.isVisible() && !this.m.TacticalDialogScreen.isAnimating())
                {
                    q.EscapeOrder<-true;
                    this.tactical_flee_screen_onFleePressed();
                }
                if("EscapeOrder" in q && !("Escaped" in q) && this.m.TacticalCombatResultScreen.isVisible() &&
                    !this.m.TacticalCombatResultScreen.isAnimating() &&
                    this.Tactical.Entities.getCombatResult()==this.Const.Tactical.CombatResult.PlayerRetreated)
                {
                    q.Escaped<-true;
                    this.logInfo("BB_COOP_NEUTRAL_SOLO_TEST_NATIVE_RETREAT battle="+p.Id);
                    this.tactical_combat_result_screen_onLeavePressed();
                }
            }
        }
'@
$ts=One $ts $a $b
if($DryRun){'BB_COOP_NEUTRAL_SOLO_STOCK_OVERLAY_DRY=PASS no_write';return}
foreach($dest in $copies.Keys){[IO.File]::WriteAllBytes($dest,$copies[$dest])}
[IO.File]::WriteAllText($w.FullName,$ws)
[IO.File]::WriteAllText($t.FullName,$ts)
'BB_COOP_NEUTRAL_SOLO_STOCK_OVERLAY_STAGE=PASS test_only'
