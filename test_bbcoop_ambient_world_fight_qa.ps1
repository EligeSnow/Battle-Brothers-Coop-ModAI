[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$NpcBattleHostEntryProbe)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Ambient faction proof requires a disposable BB role.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected ambient proof path'}
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a='		this.coopUpdateMapClockAndCompany(rootCold);'
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
           rootCold.coopNativeLocalPartyId()=="party_A" && rootCold.coopNativePeerLink()=="LIVE" &&
           rootCold.coopNativeWorldPauseState()=="RUNNING" && rootCold.coopNativeWorldPhase()=="WORLD" &&
           !this.m.MenuStack.hasBacksteps() && !this.isPaused())
        {
            if(!("CoopAmbientFightQA" in rootCold))
            {
                local factions=this.World.FactionManager, anchor=this.getPlayer().getTile();
                local animal=factions.getFactionOfType(this.Const.FactionType.Bandits);
                local guard=factions.getFactionOfType(this.Const.FactionType.NobleHouse);
                local other=this.m.CoopWorldSync.getRemoteEntity(), start=null, end=null;
                rootCold.CoopAmbientFightQA<-{Ids=null,Done=false,Contact=false,Combat=0};
                if(animal!=null && guard!=null && other!=null)
                {
                    foreach(delta in [[6,0],[0,6],[-6,0],[0,-6],[5,2],[-5,-2]])
                    {
                        local x=anchor.Coords.X+delta[0], y=anchor.Coords.Y+delta[1];
                        if(!this.World.isValidTile(x,y) || !this.World.isValidTile(x+1,y)) continue;
                        local a=this.World.getTile(x,y), b=this.World.getTile(x+1,y);
                        if(a==null || b==null || a.IsOccupied || b.IsOccupied ||
                           a.Type==this.Const.World.TerrainType.Ocean || b.Type==this.Const.World.TerrainType.Ocean ||
                           a.getDistanceTo(other.getTile())<4 || b.getDistanceTo(other.getTile())<4 ||
                           a.getDistanceTo(anchor)<4 || b.getDistanceTo(anchor)<4) continue;
                        start=a;end=b;break;
                    }
                }
                if(start==null) this.logWarning("BB_COOP_AMBIENT_TEST_REFUSED chosen_field_unavailable");
                else
                {
                    local thug=this.Const.World.Spawn.Troops.BanditThug, foot=this.Const.World.Spawn.Troops.Footman;
                    local bandit=[{Cost=61,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
                        Body="figure_bandit_01",Troops=[{Type=thug,Num=7}]}];
                    local patrol=[{Cost=54,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
                        Body="figure_noble_01",Troops=[{Type=foot,Num=4}]}];
                    local b=animal.spawnEntity(start,"QA walking bandits",false,bandit,61),
                        g=guard.spawnEntity(end,"QA town patrol",false,patrol,54);
                    if(b!=null && g!=null && !b.isAlliedWith(g) && b.getController()!=null && g.getController()!=null)
                    {
                        foreach(a in [b,g])
                        {
                            a.setDiscovered(true);
                            local roam=this.new("scripts/ai/world/orders/roam_order");
                            roam.setAllTerrainAvailable();
                            roam.setTerrain(this.Const.World.TerrainType.Ocean,false);
                            roam.setTerrain(this.Const.World.TerrainType.Mountains,false);
                            roam.setAvoidHeat(false);
                            roam.setTime(this.World.getTime().SecondsPerDay);
                            a.getController().addOrder(roam);
                        }
                        rootCold.CoopAmbientFightQA.Ids=[b.getID(),g.getID()];
                        this.logInfo("BB_COOP_AMBIENT_ACTUAL_STOCK_SPAWN role=party_A");
                    }
                    else this.logWarning("BB_COOP_AMBIENT_TEST_REFUSED stock_unavailable");
                }
            }
            local q=rootCold.CoopAmbientFightQA;
            if(q.Ids!=null && !q.Done)
            {
                local x=this.World.getEntityByID(q.Ids[0]), y=this.World.getEntityByID(q.Ids[1]);
                if(!q.Contact && x!=null && y!=null && x.isAlive() && y.isAlive() &&
                   x.isInCombat() && y.isInCombat() && x.getCombatID()>0 && x.getCombatID()==y.getCombatID())
                {
                    q.Contact=true;
                    q.Combat=x.getCombatID();
                    this.logInfo("BB_COOP_AMBIENT_ACTUAL_STOCK_FIGHT role=party_A bandits_vs_patrol id="+q.Combat);
                }
                if(q.Contact && (x==null || !x.isAlive() || y==null || !y.isAlive() ||
                   (!x.isInCombat() && !y.isInCombat())))
                {
                    q.Done=true;
                    this.logInfo("BB_COOP_AMBIENT_ACTUAL_STOCK_END role=party_A id="+q.Combat);
                }
            }
        }
'@
if($NpcBattleHostEntryProbe){
    foreach($module in 'coop_world_npc_battle_entry.nut','coop_world_npc_battle_field.nut','coop_world_combat_exclusion.nut','coop_neutral_field_scene_plan.nut','coop_hostile_troop_manifest.nut'){
        $src=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$module")
        if($src.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected ambient module'}
        $out=Join-Path $r.FullName "scripts\$module"
        if(Test-Path -LiteralPath $out){
            if((Get-FileHash -LiteralPath $out).Hash -cne (Get-FileHash -LiteralPath $src.FullName).Hash){throw 'Ambient module collision'}
        }elseif(!$DryRun){[IO.File]::Copy($src.FullName,$out,$false)}
    }
    $probe=@'

    function coopQAAmbientEnter(rt,q)
    {
        if(!q.Contact || this.isInLoadingScreen()) return;
        if("Engage" in q)
        {
            if(q.Engage && this.m.CombatDialog.isVisible() && !this.m.CombatDialog.isAnimating())
            {
                q.Engage=false;
                this.combat_dialog_module_onEngagePressed();
            }
            return;
        }
        if(q.Done || !this.isVisible() || this.isPaused() || this.m.MenuStack.hasBacksteps()) return;
        local w=this.World, player=this.getPlayer(), now=this.Time.getRealTimeF(),
            target=w.getEntityByID(q.Ids[0]), ally=w.getEntityByID(q.Ids[1]);
        if(target==null || ally==null || !target.isAlive() || !ally.isAlive() ||
           target.getCombatID()!=q.Combat || ally.getCombatID()!=q.Combat) return;
        if(!("EntryAt" in q))
        {
            local dst=null, t=target.getTile(), radius=this.Const.World.CombatSettings.CombatPlayerDistance;
            foreach(d in [[0,0],[1,0],[0,1],[-1,0],[0,-1]])
            {
                local x=t.Coords.X+d[0], y=t.Coords.Y+d[1];
                if(!w.isValidTile(x,y)) continue;
                local near=w.getTile(x,y);
                if(near==null || near.Type==this.Const.World.TerrainType.Ocean || near.IsOccupied) continue;
                local xy=near.Pos, r2=radius*radius, b=ally.getPos(), n=target.getPos();
                if((xy.X-n.X)*(xy.X-n.X)+(xy.Y-n.Y)*(xy.Y-n.Y)>r2 ||
                   (xy.X-b.X)*(xy.X-b.X)+(xy.Y-b.Y)*(xy.Y-b.Y)>r2*4) continue;
                local good=true;
                foreach(u in w.getAllEntitiesAtPos(xy,radius*2))
                    if(u!=null && u!=ally && u!=target && u!=player && u.isAlive() && u.isAttackable() &&
                       u.getFaction()!=0 && u.getVisibilityMult()!=0) {good=false;break;}
                if(good){dst=near;break;}
            }
            if(dst==null) {q.Done=true;this.logWarning("BB_COOP_NPC_BATTLE_HOST_NO_ISOLATED_ENTRY_TILE");return;}
            // Position only the disposable player for the real world-click test.
            player.setPath(null);player.setDestination(null);player.setPos(dst.Pos);
            w.getCamera().moveTo(player);
            q.EntryAt<-now;
            return;
        }
        if(now-q.EntryAt<0.25) return;
        local gate=this.new("scripts/coop_world_combat_exclusion"), entry=this.new("scripts/coop_world_npc_battle_entry"),
            snap=entry.inspect(w,w.Combat,target,"party_A",player.getTile(),gate,rt);
        if(snap==null || snap.Parties.len()!=2)
        {
            if(now-q.EntryAt>3){q.Done=true;this.logWarning("BB_COOP_NPC_BATTLE_HOST_LIVE_PLAN_UNAVAILABLE");}
            return;
        }
        local field=this.new("scripts/coop_world_npc_battle_field"), cat=field.catalogs(this.Const.World.Spawn.Troops),
            wire=field.encode(snap,cat), cohorts=field.decode(wire,target.getID().tostring(),cat);
        if(cohorts==null || cohorts.Stock!=q.Combat.tostring() || cohorts.Parties.len()!=2)
            throw "BB_COOP_NPC_BATTLE_HOST_PLAN_WRONG_COHORT";
        local screen=this.Settings.getVideoMode(), cam=w.getCamera(), hit=null;
        for(local sy=(screen.Height*0.22).tointeger();sy<(screen.Height*0.78).tointeger() && hit==null;sy+=5)
        for(local sx=(screen.Width*0.23).tointeger();sx<(screen.Width*0.77).tointeger();sx+=5)
        {
            foreach(u in w.getAllEntitiesAndOneLocationAtPos(cam.screenToWorld(sx,sy),1.0))
                if(u!=null && u.getID()==target.getID()) {hit={X=sx,Y=sy};break;}
            if(hit!=null) break;
        }
        if(hit==null)
        {
            if(now-q.EntryAt>3){q.Done=true;this.logWarning("BB_COOP_NPC_BATTLE_HOST_NO_SCREEN_PICK");}
            return;
        }
        local mouse={X=hit.X,Y=hit.Y,getID=function(){return 1;},getState=function(){return 1;},
            getX=function(){return this.X;},getY=function(){return this.Y;}};
        q.Expected<-cohorts;
        this.onMouseInput(mouse);
        if(this.m.EngageCombatPos==null)
        {
            q.Done=true;
            this.logWarning("BB_COOP_NPC_BATTLE_HOST_NO_STOCK_DIALOG");
            return;
        }
        q.Engage<-true;
        this.logInfo("BB_COOP_NPC_BATTLE_HOST_CLICK stock="+cohorts.Stock+
            " target="+cohorts.Opponent+" parties=2 troops="+cohorts.TroopCount);
    }


'@
    $more=@'

        if("CoopAmbientFightQA" in rootCold && rootCold.coopNativeLocalPartyId()=="party_A")
        {
            local q=rootCold.CoopAmbientFightQA;
            if(q.Ids!=null && !q.Contact && !("StockSetup" in q))
            {
                q.StockSetup<-true;
                local a=this.World.getEntityByID(q.Ids[0]), b=this.World.getEntityByID(q.Ids[1]);
                if(a!=null && b!=null && !a.isInCombat() && !b.isInCombat())
                {
                    this.World.Combat.startCombat(a,b);
                    this.logInfo("BB_COOP_NPC_BATTLE_HOST_FIXTURE_CONTACT ids="+a.getID()+","+b.getID());
                }
            }
            this.coopQAAmbientEnter(rootCold,q);
        }

'@
    $assert=@'

        local ambientRt=this.getroottable();
        if("CoopAmbientFightQA" in ambientRt && "Engage" in ambientRt.CoopAmbientFightQA)
        {
            local qa=ambientRt.CoopAmbientFightQA, expected=qa.Expected, seen={};
            if(!properties.InCombatAlready || properties.Parties.len()!=expected.Parties.len() ||
                properties.Entities.len()!=expected.TroopCount)
                throw "BB_COOP_NPC_BATTLE_HOST_STOCK_PROPERTIES_MISMATCH";
            foreach(unit in properties.Parties)
            {
                local match=null;
                foreach(c in expected.Parties) if(c.Id==unit.getID()) {match=c;break;}
                if(match==null || match.Faction!=unit.getFaction() || unit.getID() in seen ||
                   match.Troops.len()!=unit.getTroops().len()) throw "BB_COOP_NPC_BATTLE_HOST_WRONG_FACTION";
                seen[unit.getID()]<-true;
            }
            qa.Launched<-true;
            this.logInfo("BB_COOP_NPC_BATTLE_HOST_STOCK_ENTRY stock="+expected.Stock+
                " exactParties="+seen.len()+" troops="+properties.Entities.len());
        }

'@
    $where='function getLocalCombatProperties('
    $after='local properties = this.getLocalCombatProperties(_pos);'
    foreach($seam in @($where,$after)){if([regex]::Matches($s,[regex]::Escape($seam)).Count -ne 1){throw 'Missing exact ambient host seam'}}
    $s=$s.Replace($where,$probe+$where).Replace($after,$after+[char]10+$assert)
    $b=$b+[char]10+$more
}
$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Ambient exact seam missing'}
if($DryRun){'BB_COOP_AMBIENT_WORLD_FIGHT_DRY=PASS no_write';return}
[IO.File]::WriteAllText($f.FullName,$s.Replace($a,$b))
'BB_COOP_AMBIENT_WORLD_FIGHT_STAGE=PASS test_only'
