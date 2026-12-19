[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[Parameter(Mandatory)][string]$Bridge,
      [Parameter(Mandatory)][ValidatePattern('^[0-9A-F]{64}$')][string]$BridgeSha256)
$ErrorActionPreference='Stop'
function Plain($p){for($n=$p;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){
    if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected guest defense role'}
}}
function Once($t,$a,$b){if([regex]::Matches($t,[regex]::Escape($a)).Count -ne 1){throw "Missing guest defense overlay seam: $a"};$t.Replace($a,$b)}
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
Plain $r
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only the disposable two-client game may stage guest defense'
}
$dll=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Bridge).ProviderPath
Plain $dll
if($dll.Name -cne 'bb-coop-bridge.dll' -or (Get-FileHash -LiteralPath $dll.FullName).Hash -cne $BridgeSha256){
    throw 'Unexpected guest defense test bridge'
}
$sc='scripts\scenarios\tactical\'
$modules=@('coop_guest_defense_target.nut','coop_guest_defense_projection.nut','coop_guest_defense_runtime.nut',
    'coop_guest_defense_offer.nut','coop_guest_defense_world_hold.nut','coop_hostile_world_contact.nut','coop_hostile_troop_manifest.nut',
    'coop_tactical_roster_manifest.nut','coop_location_tactical_map.nut','coop_tactical_starter_kit.nut',
    'coop_tactical_vitals_projection.nut','scenarios\tactical\coop_location_siege_scene.nut',
    'scenarios\tactical\coop_guest_neutral_field_scene.nut')
foreach($name in $modules){
    $p=Get-Item -LiteralPath (Join-Path $PSScriptRoot "src\scripts\$name")
    Plain $p
    $dst=Join-Path $r.FullName "scripts\$name"
    $null=[IO.Directory]::CreateDirectory((Split-Path -Parent $dst))
    Plain (Get-Item -LiteralPath (Split-Path -Parent $dst))
    if(Test-Path -LiteralPath $dst){Plain (Get-Item -LiteralPath $dst)}
    [IO.File]::Copy($p.FullName,$dst,$true)
}
$rel='scripts\ai\world\behaviors\ai_world_attack.nut'
$old=Join-Path (Split-Path -Parent $PSScriptRoot) "vanilla-1.5.0.15\$rel"
$ai=Join-Path $r.FullName $rel
if(Test-Path -LiteralPath $ai){throw 'Do not overwrite another AI overlay'}
$code=& (Join-Path $PSScriptRoot 'build_bbcoop_guest_defense_stock_ai_overlay_qa.ps1') -Stock $old
$null=[IO.Directory]::CreateDirectory((Split-Path -Parent $ai))
Plain (Get-Item -LiteralPath (Split-Path -Parent $ai))
[IO.File]::WriteAllText($ai,$code)
& (Join-Path $PSScriptRoot 'stage_bbcoop_world_combat_exclusion_qa.ps1') -Mod $r.FullName
$world=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\world_state.nut')
$tactical=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
Plain $world;Plain $tactical
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$t=[IO.File]::ReadAllText($tactical.FullName).Replace([string][char]13,'')
$w=Once $w 'this.coopUpdateMapClockAndCompany(rootCold);' @'
this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            rootCold.coopNativePeerLink()=="LIVE" && this.m.CoopWorldSync!=null)
            this.coopQAGuestDefenseWorld(rootCold);
'@
$w=Once $w 'function setPause( _f )' @'
function coopQAGuestDefenseWorld(rt)
    {
        local now=this.Time.getRealTimeF(), role=rt.coopNativeLocalPartyId(),
            sync=this.m.CoopWorldSync, player=this.getPlayer(), clock=this.Time;
        if(player==null || player.getTile()==null) return;
        if(!("CoopGuestDefenseQA" in rt))
        {
            local core=this.new("scripts/coop_guest_defense_runtime"),
                kit=this.new("scripts/coop_tactical_roster_manifest"),
                troop=this.Const.World.Spawn.Troops.BanditThug;
            if(!core.configure(rt) || !kit.configure(role,rt.coopNativeSessionSeed(),true))
                throw "BB_GUEST_DEFENSE_QA_CONFIG";
            local catalog=this.new("scripts/coop_hostile_troop_manifest").localCatalog({Thug=troop});
            rt.CoopGuestDefenseQA<-{Core=core,Codec=kit,Own=null,LastSend=null,RosterAt=null,
                Spawn=null,Angle=null,Chosen=false,Pursuit=false,SpawnDist=null,Tac=false,
                Held=false,Field=null,Catalog=catalog,PeerView=false,TraceAt=0.0,ScoreAt=0.0,
                MapTraceAt=0.0,MapWitness={},WorldHold=null,HoldAt=null,HoldChecked=false,TacticalTurn=null,
                ThirdPartyChecked=false, MapReported=false, MapSeenAt=null, PreparedAt=null};
            if(role=="party_A")
            {
                local hold=this.new("scripts/coop_guest_defense_world_hold"), world=this.World;
                rt.CoopGuestDefenseQA.WorldHold=hold;
                rt.CoopGuestDefenseIsHeld<-function(u){return hold.blocks(rt,world,u);};
            }
        }
        local qa=rt.CoopGuestDefenseQA, core=qa.Core, paused=rt.coopNativeWorldPauseState()!="RUNNING";
        if(role=="party_B" && qa.Own==null)
        {
            local wire=qa.Codec.encodeLocal("900001",this.World.getPlayerRoster());
            if(wire!=null && rt.coopNativePublishGuestRosterManifest(wire)=="QUEUED")
                qa.Own=qa.Codec.parseReport(wire,"party_B",rt.coopNativeSessionSeed());
        }
        core.tick(sync,qa.Own,this.World.Assets,player,paused,now);
        if(paused) return;
        if(role=="party_A")
        {
            local held=qa.WorldHold.tick(rt,this.World);
            if(held=="held" && !qa.ThirdPartyChecked)
            {
                local enemy=qa.Field.Enemy, tile=enemy.getTile(),
                    guard=this.World.FactionManager.getFactionOfType(this.Const.FactionType.NobleHouse),
                    foot=this.Const.World.Spawn.Troops.Footman, from=null;
                for(local d=0;d<6;++d)
                    if(tile.hasNextTile(d))
                    {
                        local candidate=tile.getNextTile(d);
                        if(!candidate.IsOccupied && candidate.Type!=this.Const.World.TerrainType.Ocean)
                        {from=candidate;break;}
                    }
                if(guard==null || from==null) throw "BB_GUEST_DEFENSE_QA_GARRISON_SETUP";
                local patrol=[{Cost=60,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
                    Body="figure_noble_01",Troops=[{Type=foot,Num=5}]}];
                local g=guard.spawnEntity(from,"QA guest defense garrison",false,patrol,60);
                if(g==null || g.isAlliedWith(enemy) || !rt.CoopReservedWorldCombat(enemy) || rt.CoopReservedWorldCombat(g))
                    throw "BB_GUEST_DEFENSE_QA_GARRISON_PREFLIGHT";
                local n=enemy.getTroops().len();
                // Deliberate direct exercise of the stock entry point. The
                // garrison is not assumed to choose an ineligible target.
                this.World.Combat.startCombat(g,enemy);
                this.World.Combat.startCombat(enemy,g);
                if(!enemy.isAlive() || enemy.isInCombat() || g.isInCombat() || enemy.getTroops().len()!=n)
                    throw "BB_GUEST_DEFENSE_QA_MAP_DOUBLE_COMBAT";
                qa.ThirdPartyChecked=true;
                this.logInfo("BB_GUEST_DEFENSE_QA_GARRISON_BLOCKED role=party_A npc="+enemy.getID()+
                    " id="+qa.Field.Encounter+" troops="+n);
            }
            if(held=="released")
                this.logInfo("BB_GUEST_DEFENSE_QA_WORLD_HOLD_RELEASED");
            if(held=="held" && !qa.HoldChecked && now-qa.HoldAt>=6.0)
            {
                qa.HoldChecked=true;
                this.logInfo("BB_GUEST_DEFENSE_QA_WORLD_HOLD_STILL role=party_A npc="+qa.Field.Field.Opponent+
                    " id="+qa.Field.Encounter+" map=true attackableByAI="+qa.Field.Enemy.isAttackableByAI());
            }
            if(!core.m.Bound && !core.bindAI(function(){return clock.getRealTimeF();}))
                return;
            local p=core.projection(now);
            if(qa.Spawn==null && p!=null)
            {
                local guestTile=p.Marker.getTile(), hostTile=player.getTile(), where=null, best=999.0;
                for(local x=-4;x<=4;++x) for(local y=-4;y<=4;++y)
                {
                    if(!this.World.isValidTile(guestTile.Coords.X+x,guestTile.Coords.Y+y)) continue;
                    local tile=this.World.getTile(guestTile.Coords.X+x,guestTile.Coords.Y+y);
                    if(tile==null || !tile.IsDiscovered || tile.Type==this.Const.World.TerrainType.Ocean ||
                        tile.Type==this.Const.World.TerrainType.Mountains) continue;
                    local dg=guestTile.getDistanceTo(tile), dh=hostTile.getDistanceTo(tile);
                    if(dg<2 || dg>4 || dh<=dg || dg>=best) continue;
                    where=tile;best=dg;
                }
                if(where==null) return;
                local faction=this.World.FactionManager.getFactionOfType(this.Const.FactionType.Bandits),
                    troop=this.Const.World.Spawn.Troops.BanditThug;
                if(faction==null) throw "BB_GUEST_DEFENSE_QA_BANDIT_FACTION";
                local template=[{Cost=80,MovementSpeedMult=1.0,VisibilityMult=1.0,VisionMult=1.0,
                    Body="figure_bandit_01",Troops=[{Type=troop,Num=8}]}];
                local unit=faction.spawnEntity(where,"QA guest defense",false,template,80);
                if(unit==null || unit.getController()==null) throw "BB_GUEST_DEFENSE_QA_BANDIT_SPAWN";
                unit.setDiscovered(true);
                local attack=unit.getController().getBehavior(this.Const.World.AI.Behavior.ID.Attack);
                if(attack==null || attack.m.Target!=null) throw "BB_GUEST_DEFENSE_QA_PRESET_TARGET";
                local roam=this.new("scripts/ai/world/orders/roam_order");
                roam.setAllTerrainAvailable();
                roam.setTerrain(this.Const.World.TerrainType.Ocean,false);
                roam.setTerrain(this.Const.World.TerrainType.Mountains,false);
                roam.setPivot(unit);
                roam.setAvoidHeat(false);
                roam.setTime(this.World.getTime().SecondsPerDay);
                unit.getController().addOrder(roam);
                qa.Spawn=unit;qa.Angle=attack;qa.SpawnDist=unit.getDistanceTo(p.Marker);
                this.logInfo("BB_GUEST_DEFENSE_QA_NPC_SPAWN role=party_A npc="+unit.getID()+" distance="+qa.SpawnDist);
            }
            if(qa.Spawn!=null && now>=qa.MapTraceAt)
            {
                qa.MapTraceAt=now+4;
                local mirror=this.m.CoopLiveWanderers, id=qa.Spawn.getID(), sent=false, xy="none";
                if(mirror!=null && mirror.m.LastBody!=null)
                {
                    local doc=mirror.decode("HM1;seq="+mirror.m.Sequence+";seed="+mirror.m.Seed+";"+mirror.m.LastBody,this.World);
                    if(doc!=null) foreach(row in doc.Rows) if(row.Id==id)
                    {
                        sent=true;xy=row.Tile.Coords.X+","+row.Tile.Coords.Y;break;
                    }
                }
                this.logInfo("BB_GUEST_DEFENSE_QA_HOST_BANDIT_MAP id="+id+" sent="+sent+
                    " xy="+xy+" hidden="+qa.Spawn.isHiddenToPlayer()+" discovered="+qa.Spawn.isDiscovered());
            }
            if(qa.Spawn!=null && now>=qa.TraceAt)
            {
                qa.TraceAt=now+4;
                local unit=qa.Spawn, ctrl=unit.getController(), active=ctrl.getActiveBehavior(), target=qa.Angle.m.Target;
                if(target!=null && "isNull" in target && target.isNull()) target=null;
                local eligible=p!=null && this.new("scripts/coop_guest_defense_target").inspect(rt,this.World,unit,p.Marker,p)!=null;
                this.logInfo("BB_GUEST_DEFENSE_QA_AI_TRACE npc="+unit.getID()+" active="+(active==null?0:active.getID())+
                    " attack="+qa.Angle.getID()+" enabled="+qa.Angle.m.IsEnabled+" projection="+(p!=null)+
                    " eligible="+eligible+" target="+(target==null?0:target.getID())+" distance="+
                    (p==null?-1:unit.getDistanceTo(p.Marker))+" seen="+(p!=null && unit.isAbleToSee(p.Marker)));
            }
            if(qa.Spawn!=null && p!=null && (qa.Angle.m.Target!=null &&
                (!("isNull" in qa.Angle.m.Target) || !qa.Angle.m.Target.isNull())) &&
                qa.Angle.m.Target.getID()==p.Marker.getID())
            {
                if(!qa.Chosen)
                {
                    qa.Chosen=true;
                    this.logInfo("BB_GUEST_DEFENSE_QA_NPC_CHOSE_GUEST npc="+qa.Spawn.getID());
                }
                local distance=qa.Spawn.getDistanceTo(p.Marker);
                if(!qa.Pursuit && distance+1.0<qa.SpawnDist &&
                    distance>this.Const.World.CombatSettings.CombatDistance)
                {
                    qa.Pursuit=true;
                    this.logInfo("BB_GUEST_DEFENSE_QA_NPC_PURSUED_GUEST npc="+qa.Spawn.getID()+" distance="+distance);
                }
            }
            if(core.m.Contact!=null && (qa.Spawn==null || core.m.Contact.Proof.EnemyId!=qa.Spawn.getID().tostring() ||
                !qa.Chosen || !qa.Pursuit))
            {
                core.m.Contact=null;
                return;
            }
            local result=core.advanceHost(this.World,qa.Catalog,!this.World.getTime().IsDaytime,now);
            if(result!=null)
            {
                qa.Field=result;
                local pin={Opponent=result.Field.Opponent,Seed=result.Field.Seed,Enemy=result.Enemy};
                if(!qa.WorldHold.arm(rt,this.World,result.Encounter,pin))
                    throw "BB_GUEST_DEFENSE_QA_WORLD_HOLD";
                qa.HoldAt=now;
                this.logInfo("BB_GUEST_DEFENSE_QA_HOST_MAP role=party_A id="+result.Encounter+" npc="+result.Field.Opponent);
            }
        }
        else if(!qa.Tac && qa.Own!=null)
        {
            local accepted=core.advanceGuest(player.getTile(),qa.Own,qa.Catalog,qa.Held,now);
            if(accepted!=null && accepted.Admission==null)
            {
                // In the first live world tick the defense path runs before
                // the regular wanderer tick. Initialize that same observer
                // here rather than letting an uninitialized map time out.
                if(this.m.CoopLiveWanderers==null) this.coopUpdateLiveWanderers(rt);
                local id=accepted.Field.Opponent.tointeger(), mirror=this.m.CoopLiveWanderers,
                    raw=rt.coopNativeRemoteHostileMap(), row=null;
                if(qa.PreparedAt==null) qa.PreparedAt=now;
                // Draw the same accepted map snapshot before yielding to the
                // tactical transition. draw() still applies the stock fog gate.
                if(mirror!=null && raw!="UNAVAILABLE")
                {
                    mirror.draw(raw,this.World);
                    local doc=mirror.decode(raw,this.World);
                    if(doc!=null) foreach(sight in doc.Rows) if(sight.Id==id){row=sight;break;}
                }
                local marker=mirror!=null && id in mirror.m.Markers ? mirror.m.Markers[id]:null;
                local rendered=marker!=null && marker.isAlive() && marker.getTile()!=null;
                local nativeSeen=row!=null && mirror.isSeenNative(this.World,row);
                if((rendered || nativeSeen) && qa.MapSeenAt==null) qa.MapSeenAt=now;
                if(!(id in qa.MapWitness) && marker!=null && marker.isAlive() && marker.getTile()!=null)
                {
                    qa.MapWitness[id]<-true;
                    local c=marker.getTile().Coords;
                    this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_BANDIT_MAP id="+id+" xy="+c.X+","+c.Y);
                }
                if(!qa.Held)
                {
                    if(!qa.MapReported && mirror!=null)
                    {
                        qa.MapReported=true;
                        local wire=mirror.decode(rt.coopNativeRemoteHostileMap(),this.World), row=null;
                        if(wire!=null) foreach(sight in wire.Rows) if(sight.Id==id){row=sight;break;}
                        local localStock=row!=null && mirror.isSeenNative(this.World,row);
                        this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_BANDIT_SYNC npc="+id+
                            " received="+(row!=null)+" discovered="+(row!=null && row.Tile.IsDiscovered)+
                            " localStock="+localStock+" marker="+(marker!=null && marker.isAlive())+
                            " remoteSeq="+(wire==null?"0":wire.Sequence)+" drawnSeq="+mirror.m.AcceptedSequence);
                    }
                    this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_PREPARED role=party_B npc="+accepted.Field.Opponent);
                }
                // Keep one visible beat on the map when the party is seen.
                // Ambushes which are genuinely hidden still proceed without
                // uncovering fog; do not make admission wait indefinitely.
                local showReady=qa.MapSeenAt!=null && now-qa.MapSeenAt>=1.2;
                local hidden=(row!=null && !row.Tile.IsDiscovered);
                qa.Held=showReady || hidden || now-qa.PreparedAt>=2.6;
                if(qa.Held)
                    this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_BANDIT_GATE npc="+id+
                        " renderer="+(mirror!=null)+" received="+(row!=null)+" hidden="+hidden+
                        " rendered="+rendered+" localStock="+nativeSeen+" visibleBeat="+showReady);
            }
            else if(accepted!=null)
            {
                local admit=accepted.Admission, f=accepted.Field, tile=player.getTile(),
                    scene=this.new("scripts/scenarios/tactical/coop_guest_neutral_field_scene");
                if(!scene.configureField(f,tile,qa.Catalog,admit,"party_B",[],qa.Own.brothers,false,false,false,true))
                    throw "BB_GUEST_DEFENSE_QA_SCENE_SETUP";
                // The installed rehearsal has already finished. Do not let
                // its stale tactical driver intercept the new native scene.
                if("CoopScopedNative" in rt)
                {
                    if(!("Returned" in rt.CoopScopedNative) || !rt.CoopScopedNative.Returned)
                        throw "BB_GUEST_DEFENSE_QA_WARM_BATTLE_ACTIVE";
                    delete rt.CoopScopedNative;
                }
                if("CoopTacticalOwnership" in rt) delete rt.CoopTacticalOwnership;
                qa.Tac=true;
                qa.Field=accepted;
                this.m.CombatStartTime=this.Time.getVirtualTimeF();
                this.Time.setVirtualTime(0);
                this.Stash.setLocked(true);
                local layer=this.RootState.add("TacticalFromWorldState","scripts/states/tactical_state");
                layer.setScenario(scene);
                this.hide();
            }
        }
    }

    function setPause( _f )
'@
$t=Once $t 'local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;' @'
if("CoopGuestDefenseQA" in root)
        {
            local d=root.CoopGuestDefenseQA;
            if(d.Tac && !d.PeerView && this.m.Scenario!=null &&
                this.Tactical.TurnSequenceBar.getActiveEntity()!=null)
            {
                local rows=this.m.Scenario.getQARows();
                foreach(row in rows) if(row.Company!="party_B") throw "BB_GUEST_DEFENSE_QA_FOREIGN_ROSTER";
                if(rows.len()!=d.Own.brothers.len() || this.m.Scenario.m.Enemies.len()==0 ||
                    this.World.State.isVisible()) throw "BB_GUEST_DEFENSE_QA_SCENE_ROSTER";
                d.PeerView=true;
                this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_BATTLE role=party_B id="+d.Field.Admission.Encounter+
                    " npc="+d.Field.Field.Opponent+" host=0 guest="+rows.len()+" enemy="+this.m.Scenario.m.Enemies.len());
            }
            if(d.PeerView && d.TacticalTurn==null)
            {
                local bar=this.Tactical.TurnSequenceBar, actor=bar.getActiveEntity();
                if(actor!=null && actor.isPlayerControlled() && !this.Tactical.Entities.isCombatFinished())
                {
                    d.TacticalTurn={Before=actor.getID(),Done=false};
                    this.setInputLocked(false);
                    bar.onNextTurnButtonPressed();
                }
            }
            else if(d.TacticalTurn!=null && !d.TacticalTurn.Done)
            {
                local next=this.Tactical.TurnSequenceBar.getActiveEntity();
                if(next!=null && next.getID()!=d.TacticalTurn.Before && !this.Tactical.Entities.isCombatFinished())
                {
                    d.TacticalTurn.Done=true;
                    this.logInfo("BB_GUEST_DEFENSE_QA_GUEST_TURN role=party_B id="+d.Field.Admission.Encounter+
                        " before="+d.TacticalTurn.Before+" after="+next.getID());
                }
            }
        }
        local isCampaignQA = this.m.Scenario != null && "CoopQACampaignEncounter" in root;
'@
[IO.File]::WriteAllText($world.FullName,$w)
[IO.File]::WriteAllText($tactical.FullName,$t)
$sq=Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\bbros-v9\bin\sq.exe')
Plain $sq
if((Get-FileHash -LiteralPath $sq.FullName).Hash -cne '9C56F6D0961BD602FCF2CFAEC045E8AD5BB1FDA4EBA774C8F119BC50AB42FC57'){
    throw 'Unexpected Squirrel compiler'
}
$manager=Join-Path $r.FullName 'scripts\entity\world\combat_manager.nut'
foreach($file in $world.FullName,$tactical.FullName,$ai,$manager){
    $temp=Join-Path $r.Parent.FullName ('guest-defense-compile-'+[guid]::NewGuid().ToString('N')+'.cnut')
    try{
       $output=(& $sq.FullName -c -o $temp $file 2>&1 | Out-String)
       if(!(Test-Path -LiteralPath $temp -PathType Leaf) -or $output -match 'Error'){throw $output}
    }finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp}}
}
$target=Get-Item -LiteralPath (Join-Path $r.Parent.FullName 'bb-coop-bridge.dll')
Plain $target
[IO.File]::Copy($dll.FullName,$target.FullName,$true)
'BB_COOP_GUEST_DEFENSE_WORLD_STAGE=PASS test_only'
