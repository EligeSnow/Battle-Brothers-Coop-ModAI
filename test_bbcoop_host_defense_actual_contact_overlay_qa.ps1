[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)][string]$StockRoot,[switch]$NaturalTarget,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an existing isolated two-role regression copy may observe native contact.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected BB host-contact test target.'}
}
$overlay=Join-Path $PSScriptRoot 'test_bbcoop_host_defense_hook_overlay_qa.ps1'
& $overlay -Mod $r.FullName -StockRoot $StockRoot -DryRun
$module='coop_hostile_world_contact.nut'
$to=Join-Path $r.FullName ('scripts\'+$module)
$from=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$module))
if(($from.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Test-Path -LiteralPath $to)){
    throw 'Native contact witness must use a regular fresh mod script.'
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if (this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            rootCold.coopNativePeerLink()=="LIVE" && rootCold.coopNativeWorldPauseState()=="RUNNING" &&
            rootCold.coopNativeLocalPartyId()=="party_A" && !("CoopHostDefenseAdapter" in rootCold))
        {
            local player=this.World.State.getPlayer(), world=this.World, clock=this.Time,
                faction=world.FactionManager.getFactionOfType(this.Const.FactionType.Bandits);
            if(player==null || faction==null) throw "BB_COOP_HOST_DEFENSE_TEST_SETUP";
            local troop=this.Const.World.Spawn.Troops.BanditThug;
            local template=[{Cost=45,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
                Body="figure_bandit_01",Troops=[{Type=troop,Num=4}]}];
            local attacker=faction.spawnEntity(player.getTile(),"QA defensive contact",false,template,45);
            if(attacker==null || attacker.getController()==null) throw "BB_COOP_HOST_DEFENSE_TEST_SPAWN";
            attacker.setDiscovered(true);
            local detector=this.new("scripts/coop_hostile_world_contact"),
                catalog=this.new("scripts/coop_hostile_troop_manifest").localCatalog({Thug=troop});
            local report=this.logInfo.bindenv(this);
            rootCold.CoopHostDefenseAdapter <- {
                Confirmed=false,
                function fromNativeContact(npc, target)
                {
                    if(this.Confirmed || npc!=attacker || target!=player) return;
                    if(!detector.fromStockAttack(rootCold,world,clock,npc,target,catalog))
                        throw "BB_COOP_HOST_DEFENSE_TEST_STOCK_CONTACT_NOT_WITNESSED";
                    local proof=detector.m.Ticket.Roster;
                    local ticket=detector.reserve(rootCold,world,clock,proof);
                    if(ticket==null || !detector.finish(rootCold,clock,ticket.Id,ticket.Order.Opponent,false))
                        throw "BB_COOP_HOST_DEFENSE_TEST_SCOPED_ABORT_FAILED";
                    this.Confirmed=true;
                    report("BB_COOP_HOST_DEFENSE_ACTUAL_AI_CONTACT role=party_A roster=verified scopedAbort=1");
                }
            };
            // Use the real stock behavior at contact. For this fixture we choose
            // the target; this is not evidence that the full AI chose a target
            // or that a native battle scene started.
            local a=attacker.getController().getBehavior(this.Const.World.AI.Behavior.ID.Attack);
            if(a==null) throw "BB_COOP_HOST_DEFENSE_TEST_NO_ATTACK_BEHAVIOR";
            a.m.Target=player;
            a.onExecute(attacker,true);
        }
'@
$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Native local contact test seam not unique'}
$s=$s.Replace($a,$b)
if(!$NaturalTarget){
    $forcedLog='            a.m.Target=player;'
    if([regex]::Matches($s,[regex]::Escape($forcedLog)).Count -ne 1){throw 'Forced contact witness seam ambiguous'}
    $s=$s.Replace($forcedLog,'            this.logInfo("BB_COOP_HOST_DEFENSE_TEST_FORCED_STOCK_CONTACT");'+[char]10+$forcedLog)
}
if($NaturalTarget){
    $forced=@'
            a.m.Target=player;
            a.onExecute(attacker,true);
'@
    $passive=@'
            if(a.m.Target!=null) throw "BB_COOP_HOST_DEFENSE_TEST_PRESET_NATIVE_TARGET";
            local roam=this.new("scripts/ai/world/orders/roam_order");
            roam.setAllTerrainAvailable();
            roam.setTerrain(this.Const.World.TerrainType.Ocean,false);
            roam.setTerrain(this.Const.World.TerrainType.Mountains,false);
            roam.setPivot(player);
            roam.setAvoidHeat(false);
            roam.setTime(this.World.getTime().SecondsPerDay);
            attacker.getController().addOrder(roam);
            rootCold.CoopNativeDefenseObserver <- {NPC=attacker,Attack=a,Next=this.Time.getRealTimeF()+5.0};
            this.logInfo("BB_COOP_HOST_DEFENSE_TEST_WAIT_NATURAL_TARGET id="+attacker.getID());
'@
    $x=$forced.Replace([string][char]13,'');$y=$passive.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($x)).Count -ne 1){throw 'Natural-target fixture no longer isolation-safe'}
    $s=$s.Replace($x,$y).Replace('Cost=45,MovementSpeedMult','Cost=80,MovementSpeedMult').
        Replace('Num=4}]}];','Num=8}]}];').Replace('false,template,45);','false,template,80);').
        Replace('roster=verified scopedAbort=1','roster=verified scopedAbort=1 naturalTarget=1')
    $tick=@'
        if (this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            rootCold.coopNativePeerLink()=="LIVE" && rootCold.coopNativeWorldPauseState()=="RUNNING" &&
            rootCold.coopNativeLocalPartyId()=="party_A" && !("CoopHostDefenseAdapter" in rootCold))
'@
    $tick=$tick.Replace([string][char]13,'')
    $trace=@'
        if("CoopNativeDefenseObserver" in rootCold && this.Time.getRealTimeF()>=rootCold.CoopNativeDefenseObserver.Next)
        {
            local obs=rootCold.CoopNativeDefenseObserver, p=this.getPlayer(), npc=obs.NPC;
            obs.Next=this.Time.getRealTimeF()+5.0;
            if(npc.isAlive() && npc.getController()!=null)
            {
                local c=npc.getController(), active=c.getActiveBehavior(), knows=false, selected=false;
                foreach(o in c.getKnownOpponents())
                    if(o.Entity!=null && !o.Entity.isNull() && o.Entity.getID()==p.getID()) knows=true;
                local target=obs.Attack.m.Target;
                if(target!=null && (!("isNull" in target) || !target.isNull())) selected=target.getID()==p.getID();
                this.logInfo("BB_COOP_HOST_DEFENSE_AI_WITNESS known="+knows+" selected="+selected+
                    " active="+(active==null?0:active.getID())+" enabled="+obs.Attack.m.IsEnabled+
                    " npcStrength="+npc.getStrength()+" playerStrength="+p.getStrength()+
                    " nativeDist="+npc.getDistanceTo(p)+" attackableByAI="+p.isAttackableByAI()+
                    " allied="+npc.isAlliedWithPlayer()+" visible="+npc.isAbleToSee(p));
            }
        }
'@
    if([regex]::Matches($s,[regex]::Escape($tick)).Count -ne 1){throw 'Natural target observer seam not unique'}
    $s=$s.Replace($tick,$trace.Replace([string][char]13,'')+[char]10+$tick)
}
if($DryRun){'BB_COOP_HOST_DEFENSE_ACTUAL_CONTACT_DRY=PASS no_write';return}
& $overlay -Mod $r.FullName -StockRoot $StockRoot
[IO.File]::Copy($from.FullName,$to,$false)
[IO.File]::WriteAllText($f.FullName,$s)
'BB_COOP_HOST_DEFENSE_ACTUAL_CONTACT_STAGE=PASS test_only'