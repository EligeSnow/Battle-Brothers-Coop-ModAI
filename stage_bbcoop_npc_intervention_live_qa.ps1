[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated regression profile may stage NPC guest entry'
}
for($n=$r;$n;$n=$n.Parent){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected guest NPC fixture'}}
$src=Join-Path $PSScriptRoot 'src\scripts'
foreach($m in 'coop_world_npc_battle_entry.nut','coop_world_npc_battle_field.nut','coop_world_npc_battle_guest_offer.nut',
       'coop_world_npc_battle_guest_runtime.nut','coop_world_encounter_inbox.nut','coop_world_plan_inbox.nut',
       'coop_guest_world_attack.nut','coop_neutral_field_scene_plan.nut','coop_hostile_troop_manifest.nut',
       'coop_location_tactical_map.nut','coop_tactical_starter_kit.nut','coop_tactical_vitals_projection.nut',
       'scenarios\tactical\coop_location_siege_scene.nut','scenarios\tactical\coop_guest_neutral_field_scene.nut',
       'scenarios\tactical\coop_npc_intervention_field_scene.nut'){
    $in=Get-Item -LiteralPath (Join-Path $src $m)
    if($in.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected NPC guest source'}
    $dst=Join-Path $r.FullName "scripts\$m"
    $folder=[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))
    for($n=$folder;$n;$n=$n.Parent){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected guest NPC module path'}}
    [IO.File]::Copy($in.FullName,$dst,$true)
}
& (Join-Path $PSScriptRoot 'stage_bbcoop_world_combat_exclusion_qa.ps1') -Mod $r.FullName
$w=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$s=[IO.File]::ReadAllText($w.FullName).Replace([string][char]13,'')
function Exact($s,$a,$b){$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'');if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact NPC guest seam: $a"};$s.Replace($a,$b)}
$lead=@'

    function coopQANpcGuestTick(rt)
    {
        local now=this.Time.getRealTimeF(), w=this.World, role=rt.coopNativeLocalPartyId(),
            seed=rt.coopNativeSessionSeed(), player=this.getPlayer(), tile=player.getTile();
        if(tile==null) return;
        if(!("CoopNpcGuestQA" in rt))
        {
            local core=this.new("scripts/coop_world_npc_battle_guest_runtime"),
                kit=this.new("scripts/coop_tactical_roster_manifest"),
                cat=this.new("scripts/coop_world_npc_battle_field").catalogs(this.Const.World.Spawn.Troops),
                gate=this.new("scripts/coop_world_combat_exclusion");
            if(!core.configure(rt,w,gate,cat) || !kit.configure(role,seed))
                throw "BB_NPC_GUEST_QA_CONFIG";
            rt.CoopNpcGuestQA<-{Core=core,Cat=cat,Kit=kit,Hint=null,Mark=null,ClickAt=null,Done=false,
                Stock=null,Own=null,Sent=null,Driver=null,Plans=null,Requests=null,Prepared=false};
            local qa=rt.CoopNpcGuestQA;
            if(role=="party_A")
            {
                qa.Requests=this.new("scripts/coop_world_encounter_inbox");
                local unused={function owns(packet){return false;}};
                if(rt.coopNativeArmWorldEncounterInbox()!="READY" ||
                   !qa.Requests.configure(rt,unused,function(packet,t){},true) ||
                   !qa.Requests.registerNpcEngagement(rt,
                        function(packet){return core.ownsHostRequest(packet);},
                        function(packet,t){core.stageHost(packet,t);}))
                    throw "BB_NPC_GUEST_QA_HOST_INBOX";
            }
            else
            {
                qa.Plans=this.new("scripts/coop_world_plan_inbox");
                qa.Driver=this.new("scripts/coop_guest_world_attack");
                if(!qa.Plans.configure(rt,true)) throw "BB_NPC_GUEST_QA_GUEST_INBOX";
            }
        }
        local q=rt.CoopNpcGuestQA;
        if(q.Done) return;
        if(role=="party_A")
        {
            if(!("CoopAmbientFightQA" in rt)) return;
            local ambient=rt.CoopAmbientFightQA;
            if(ambient.Ids==null) return;
            if(q.Stock==null)
            {
                local x=w.getEntityByID(ambient.Ids[0]), y=w.getEntityByID(ambient.Ids[1]),
                    other=this.m.CoopWorldSync.getRemoteEntity(), start=null,end=null;
                if(x==null || y==null || other==null || other.getTile()==null) return;
                local near=other.getTile(), px=near.Coords.X, py=near.Coords.Y;
                foreach(delta in [[1,0],[0,1],[-1,0],[0,-1],[1,-1],[-1,1],[1,1],[-1,-1]])
                {
                    if(!w.isValidTile(px+delta[0],py+delta[1])) continue;
                    local t=w.getTile(px+delta[0],py+delta[1]);
                    if(t==null || t.IsOccupied || !t.IsDiscovered || t.Type==this.Const.World.TerrainType.Ocean ||
                       t.getDistanceTo(near)>2 || t.ID==tile.ID) continue;
                    if(start==null) start=t;
                    else if(start.getDistanceTo(t)<=2){end=t;break;}
                }
                if(start==null || end==null) {q.Done=true;throw "BB_NPC_GUEST_QA_NO_PAIR_TILES";}
                x.setPath(null); x.setDestination(null); x.setPos(start.Pos);
                y.setPath(null); y.setDestination(null); y.setPos(end.Pos);
                w.Combat.startCombat(x,y);
                if(!x.isInCombat() || x.getCombatID()!=y.getCombatID()) throw "BB_NPC_GUEST_QA_NO_STOCK_FIGHT";
                q.Stock=x.getCombatID();
                local wire="NPSB1;rev=0;NPC_INTERVENTION_QA;seed="+seed+";id="+x.getID();
                local pub=rt.coopNativePublishNpcEntityStream(wire);
                if(pub.find("QUEUED:")!=0) throw "BB_NPC_GUEST_QA_HINT_REFUSED";
                this.logInfo("BB_NPC_GUEST_QA_STOCK_FIGHT stock="+q.Stock+" hostile="+x.getID()+" patrol="+y.getID());
            }
            q.Requests.pumpNeutral(rt,now);
            if(q.Core.m.Ticket!=null)
            {
                if(!q.Prepared){q.Prepared=true;this.logInfo("BB_NPC_GUEST_QA_OFFER_SENT stock="+q.Stock);}
                local cmd=rt.coopNativeTakeGuestTactical();
                local job=q.Core.advanceHost(cmd,now);
                if(job!=null)
                {
                    q.Done=true;
                    this.logInfo("BB_NPC_GUEST_QA_HOST_ADMITTED stock="+job.Stock+" encounter="+job.Encounter+
                        " opposingParties="+job.Parties.len());
                }
            }
            return;
        }
        if(q.Own==null)
        {
            local rm=q.Kit.encodeLocal("900103",w.getPlayerRoster());
            if(rm==null || rt.coopNativePublishGuestRosterManifest(rm)!="QUEUED") return;
            local row=q.Kit.parseReport(rm,role,seed);
            if(row==null) throw "BB_NPC_GUEST_QA_GUEST_ROSTER";
            q.Own=row.brothers;
        }
        if(q.Hint==null)
        {
            local wire=q.Plans.take(rt,"NPC_STREAM",now);
            if(wire=="UNAVAILABLE") return;
            local codec=this.new("scripts/coop_encounter_snapshot"),
                head="NPSB1;rev=0;NPC_INTERVENTION_QA;seed="+seed+";id=";
            if(wire.find(head)!=0 || !codec.boundedDecimal(wire.slice(head.len()),"2147483647")) return;
            q.Hint=wire.slice(head.len());
        }
        if(q.ClickAt==null)
        {
            this.coopUpdateLiveWanderers(rt);
            local mirror=this.m.CoopLiveWanderers, id=q.Hint.tointeger();
            if(mirror==null || !(id in mirror.m.Markers)) return;
            local mark=mirror.m.Markers[id];
            if(mark==null || !mark.isAlive() || mark.getTile()==null || tile.getDistanceTo(mark.getTile())>2) return;
            local screen=this.Settings.getVideoMode(), cam=w.getCamera(), hit=null;
            for(local sy=(screen.Height*0.15).tointeger();sy<(screen.Height*0.82).tointeger() && hit==null;sy+=5)
            for(local sx=(screen.Width*0.16).tointeger();sx<(screen.Width*0.84).tointeger();sx+=5)
            {
                foreach(u in w.getAllEntitiesAndOneLocationAtPos(cam.screenToWorld(sx,sy),1.0))
                    if(u!=null && u.getID()==mark.getID()) {hit={X=sx,Y=sy};break;}
                if(hit!=null) break;
            }
            if(hit==null) return;
            local mouse={X=hit.X,Y=hit.Y,getID=function(){return 1;},getState=function(){return 1;},
                getX=function(){return this.X;},getY=function(){return this.Y;}};
            q.Mark=mark;
            this.onMouseInput(mouse);
            if(q.ClickAt==null) throw "BB_NPC_GUEST_QA_STOCK_CLICK_NOT_PICKED";
        }
        if(q.Sent==null)
        {
            local s=q.Driver.update(rt,w,this.Time,player);
            if(s!="requested") return;
            q.Sent=q.Driver.m.Intent;
            if(!q.Core.stageGuest(q.Sent,now)) throw "BB_NPC_GUEST_QA_OWN_WQ1";
        }
        local wire=q.Plans.take(rt,"NPC_ENGAGEMENT1",now);
        local scene=this.new("scripts/scenarios/tactical/coop_npc_intervention_field_scene");
        local accept=q.Core.advanceGuest(wire,tile,now,q.Own,function(field,rows){
            local fake={Encounter="1",Opponent=field.Opponent,Role="party_B",Authority="party_B",Kind="npc_stock_intervention"};
            return scene.configureIntervention(field,w.getTile(field.X,field.Y),q.Cat,fake,"party_B",rows);
        });
        if(accept==null) return;
        scene=this.new("scripts/scenarios/tactical/coop_npc_intervention_field_scene");
        local f=accept.Field, ad=accept.Admission, site=w.getTile(f.X,f.Y);
        if(!scene.configureIntervention(f,site,q.Cat,ad,"party_B",accept.Own)) throw "BB_NPC_GUEST_QA_SCENE_SETUP";
        q.Done=true;
        if("CoopScopedNative" in rt) delete rt.CoopScopedNative;
        if("CoopTacticalOwnership" in rt) delete rt.CoopTacticalOwnership;
        this.logInfo("BB_NPC_GUEST_QA_LAUNCH stock="+f.Stock+" encounter="+ad.Encounter+" target="+ad.Opponent);
        this.m.CombatStartTime=this.Time.getVirtualTimeF();
        this.Time.setVirtualTime(0);
        this.Stash.setLocked(true);
        local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
        layer.setScenario(scene);
        this.hide();
    }


'@
$s=Exact $s 'function getLocalCombatProperties(' ($lead+'function getLocalCombatProperties(')
$tick=@'
		this.coopUpdateLiveWanderers(rootCold);
'@
$patch=@'
		this.coopUpdateLiveWanderers(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
           !this.isPaused() && !this.m.MenuStack.hasBacksteps() && rootCold.coopNativePeerLink()=="LIVE" &&
           rootCold.coopNativeWorldPauseState()=="RUNNING")
            this.coopQANpcGuestTick(rootCold);
'@
$s=Exact $s $tick $patch
$a=@'
						if (entity.isParty())
						{
							local rt=this.getroottable();
							if("CoopReservedWorldCombat" in rt && rt.CoopReservedWorldCombat(entity)) continue;
'@
$b=@'
						if (entity.isParty())
						{
							local rt=this.getroottable();
							if("CoopReservedWorldCombat" in rt && rt.CoopReservedWorldCombat(entity)) continue;
                            if("CoopNpcGuestQA" in rt && rt.coopNativeLocalPartyId()=="party_B")
                            {
                                local q=rt.CoopNpcGuestQA, v=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
                                if(!q.Done && q.Mark!=null && entity.getID()==q.Mark.getID() && q.ClickAt==null &&
                                   q.Driver.select({Role="party_B",Marker=q.Mark,LocalMarkerId=q.Mark.getID(),
                                       View=v,Reinforce=false,VerifiedHostile=true,HostOpponent=q.Hint},this.Time))
                                {
                                    q.ClickAt=this.Time.getRealTimeF();
                                    this.logInfo("BB_NPC_GUEST_QA_CLICK opponent="+q.Hint);
                                    return true;
                                }
                            }
'@
$s=Exact $s $a $b
[IO.File]::WriteAllText($w.FullName,$s)
$sq=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\bbros-v9\bin\sq.exe')
if((Get-FileHash -LiteralPath $sq.FullName).Hash -cne '9C56F6D0961BD602FCF2CFAEC045E8AD5BB1FDA4EBA774C8F119BC50AB42FC57'){throw 'Unexpected compiler'}
$temp=Join-Path $r.Parent.FullName ('npc-intervention-qa-compile-'+[guid]::NewGuid().ToString('N')+'.cnut')
try{
    $o=& $sq.FullName -c -o $temp $w.FullName 2>&1 | Out-String
    if(!(Test-Path -LiteralPath $temp -PathType Leaf) -or $o -match 'Error'){throw $o}
}finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp}}
'BB_COOP_NPC_BATTLE_GUEST_LIVE_STAGE=PASS test_only'
