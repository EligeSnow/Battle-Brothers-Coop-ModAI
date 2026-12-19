[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun,[switch]$AfterTown,[switch]$AfterContract)
$ErrorActionPreference='Stop'
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
$fixture=$root.Parent.Parent.Parent.Parent.Parent
if(!$root.PSIsContainer -or $root.Name -cne 'mod' -or $root.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $root.Parent.Parent.Name -cne 'role-qa' -or $fixture.Parent.FullName -cne 'C:\Games' -or
   $fixture.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){throw 'Map click check needs a disposable game role'}
$f=Get-Item -LiteralPath (Join-Path $root.FullName 'scripts\states\world_state.nut')
for($n=$f;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected map click proof'}}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
$a='\t\tthis.coopUpdateMapClockAndCompany(rootCold);'.Replace('\t',[string][char]9)
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
        if(this.coopLivePreviewWorld(rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
            !this.isPaused() && !this.m.MenuStack.hasBacksteps() && !this.World.Assets.isCamping() &&
            this.m.EscortedEntity==null && rootCold.coopNativeWorldPauseState()=="RUNNING" &&
            rootCold.coopNativePeerLink()=="LIVE")
        {
            local guest=rootCold.coopNativeLocalPartyId()=="party_B", cam=this.World.getCamera(),
                now=this.Time.getRealTimeF(), own=this.getPlayer().getTile();
            if(!("CoopClickMotionQA" in rootCold))
                rootCold.CoopClickMotionQA<-{At=now,Goal=null,Attempted=false,Done=false,LastId=null,LastPos=null,Next=now};
            local q=rootCold.CoopClickMotionQA;
            if(guest && !q.Attempted && now-q.At>=3.0)
            {
                q.Attempted=true;
                local v=this.Settings.getVideoMode(), nav=this.World.getNavigator(), settings=nav.createSettings(),
                    w=this.World,pick=null;
                settings.ActionPointCosts=this.Const.World.TerrainTypeNavCost;
                settings.RoadMult=1.0/this.Const.World.MovementSettings.RoadMult;
                foreach(d in [3,4,2])
                {
                    for(local y=(v.Height*0.20).tointeger();y<(v.Height*0.73).tointeger() && pick==null;y+=26)
                    for(local x=(v.Width*0.2).tointeger();x<(v.Width*0.79).tointeger();x+=26)
                    {
                        local pos=cam.screenToWorld(x,y), xy=w.worldToTile(pos);
                        if(!w.isValidTile(xy.X,xy.Y)) continue;
                        local a=w.getTile(xy);
                        if(a==null || !a.IsDiscovered || a.IsOccupied || own.getDistanceTo(a)!=d ||
                           a.Type==this.Const.World.TerrainType.Ocean ||
                           w.getAllEntitiesAndOneLocationAtPos(pos,1.0).len()!=0) continue;
                        if("CoopColdContractClickQA" in rootCold)
                        {
                            local assign=rootCold.CoopColdContractClickQA.Probe.site();
                            if(assign!=null && assign.getTile()!=null && assign.getTile().getDistanceTo(a)<=2)continue;
                        }
                        local route=nav.findPath(own,a,settings,0);
                        if(route==null || route.isEmpty())continue;
                        pick={Tile=a,X=x,Y=y,Dist=d};break;
                    }
                    if(pick!=null)break;
                }
                if(pick!=null)
                {
                    q.Goal=pick.Tile;
                    local xy=pick.Tile.Coords, start=own.Coords;
                    local mouse={X=pick.X,Y=pick.Y,getID=function(){return 1;},getState=function(){return 1;},
                        getX=function(){return this.X;},getY=function(){return this.Y;}};
                    this.onMouseInput(mouse); // native world click; never call setPath or teleport from the probe
                    this.logInfo("BB_COOP_CLICK_QA_STOCK_INPUT role=party_B from="+start.X+","+start.Y+
                        " to="+xy.X+","+xy.Y+" distance="+pick.Dist);
                }
                else this.logWarning("BB_COOP_CLICK_QA_NO_LEGAL_SCREEN_CELL");
            }
            if(guest && q.Goal!=null && !q.Done && own.ID==q.Goal.ID)
            {
                q.Done=true;
                local pt=own.Coords;
                this.logInfo("BB_COOP_CLICK_QA_STOCK_ARRIVAL role=party_B tile="+pt.X+","+pt.Y);
            }
            if(!guest && now>=q.Next)
            {
                q.Next=now+0.16;
                local other=this.m.CoopWorldSync.getRemoteEntity();
                if(other!=null && other.isAlive())
                {
                    local tile=other.getTile(), p=other.getPos();
                    if(tile!=null && (q.LastPos==null || q.LastPos.X!=p.X || q.LastPos.Y!=p.Y))
                    {
                        local xy=tile.Coords;
                        q.LastPos={X=p.X,Y=p.Y};
                        this.logInfo("BB_COOP_CLICK_QA_REMOTE_RENDER role=party_A tile="+
                            xy.X+","+xy.Y+" pos="+p.X+","+p.Y);
                    }
                }
            }
        }
'@
if($AfterTown){
    $witness='
        if(rootCold.coopNativeLocalPartyId()=="party_B" && this.coopLivePreviewWorld(rootCold) &&
           rootCold.coopNativePeerLink()=="LIVE")
        {
            local now=this.Time.getRealTimeF();
            if(!("CoopTownClickQA" in rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
               !this.isPaused() && !this.m.MenuStack.hasBacksteps())
            {
                local own=this.getPlayer(), tile=own.getTile(), town=null, best=50000;
                foreach(s in this.World.EntityManager.getSettlements())
                {
                    if(s==null || !s.isAlive() || !s.isEnterable() || !s.isAlliedWithPlayer() ||
                       s.getTile()==null)continue;
                    local dist=tile.getDistanceTo(s.getTile());
                    if(dist<best){best=dist;town=s;}
                }
                if(town==null)throw "BB_COOP_TOWN_QA_NO_STOCK_SETTLEMENT";
                rootCold.CoopTownClickQA <- {At=now,Phase=1};
                // The QA staging starts at the town gate. Only the movement
                // AFTER the actual UI Leave callback counts as travel proof.
                own.setPath(null);
                own.setDestination(null);
                own.setPos(town.getPos());
                if(!this.enterLocation(town))throw "BB_COOP_TOWN_QA_STOCK_ENTRY_REFUSED";
                this.logInfo("BB_COOP_TOWN_QA_ENTRY role=party_B");
            }
            if("CoopTownClickQA" in rootCold)
            {
                local a=rootCold.CoopTownClickQA;
                if(a.Phase==1 && this.m.WorldTownScreen.isVisible() && !this.m.WorldTownScreen.isAnimating() &&
                    this.m.MenuStack.hasBacksteps() && this.m.IsGameAutoPaused)
                {
                    a.At=now;a.Phase=2;
                    this.logInfo("BB_COOP_TOWN_QA_LOCAL_MODAL role=party_B shared="+rootCold.coopNativeWorldPauseState());
                }
                else if(a.Phase==2 && now-a.At>=8.5)
                {
                    this.town_screen_main_dialog_module_onLeaveButtonClicked();
                    a.At=now;a.Phase=3;
                }
                else if(a.Phase==3 && !this.m.WorldTownScreen.isVisible() && !this.m.MenuStack.hasBacksteps() &&
                    !this.isPaused() && !this.m.IsGameAutoPaused && rootCold.coopNativeWorldPauseState()=="RUNNING")
                {
                    a.Phase=4;
                    this.logInfo("BB_COOP_TOWN_QA_STOCK_LEFT_AND_RUNNING role=party_B");
                }
            }
        }
'
    $b=$b.Replace($a,$a+[char]10+$witness)
    $need='            if(guest && !q.Attempted && now-q.At>=3.0)'
    if([regex]::Matches($b,[regex]::Escape($need)).Count -ne 1){throw 'Missing post-town click gate'}
    $b=$b.Replace($need,'            if(guest && !q.Attempted && now-q.At>=3.0 && ("CoopTownClickQA" in rootCold && rootCold.CoopTownClickQA.Phase==4))')
}
if($AfterContract){
    $witness='
        if(rootCold.coopNativeLocalPartyId()=="party_B" && this.coopLivePreviewWorld(rootCold) &&
           rootCold.coopNativePeerLink()=="LIVE")
        {
            if(!("CoopColdContractClickQA" in rootCold) && this.isVisible() && !this.isInLoadingScreen() &&
               !this.isPaused() && !this.m.MenuStack.hasBacksteps())
            {
                if(this.World.Contracts.getActiveContract()!=null)throw "BB_COOP_CONTRACT_CLICK_QA_ALREADY_ACTIVE";
                local accept=this.new("scripts/coop_stock_location_contract_qa");
                if(!accept.prepare("party_B",this.getPlayer().getTile()))
                    throw "BB_COOP_CONTRACT_CLICK_QA_NO_NATIVE_COURIER";
                rootCold.CoopColdContractClickQA<-{Probe=accept,Done=false,ID=null};
            }
            if("CoopColdContractClickQA" in rootCold)
            {
                local cap=rootCold.CoopColdContractClickQA;
                if(!cap.Done && cap.Probe.driveAcceptance(this))
                {
                    local own=this.World.Contracts.getActiveContract();
                    if(own==null || own.getType()!="contract.deliver_item" ||
                        this.m.MenuStack.hasBacksteps()) throw "BB_COOP_CONTRACT_CLICK_QA_REJECTED";
                    cap.Done=true;cap.ID=own.getID();
                    this.logInfo("BB_COOP_CONTRACT_CLICK_QA_NATIVE_PICKUP role=party_B id="+cap.ID);
                }
                if(cap.Done && this.World.Contracts.getActiveContract().getID()!=cap.ID)
                    throw "BB_COOP_CONTRACT_CLICK_QA_CHANGED_ACTIVE";
            }
        }
'
    if($AfterTown){throw 'Town-only and stock contract movement are separate test cases'}
    $b=$b.Replace($a,$a+[char]10+$witness)
    $need='            if(guest && !q.Attempted && now-q.At>=3.0)'
    if([regex]::Matches($b,[regex]::Escape($need)).Count -ne 1){throw 'Missing post-contract click gate'}
    $b=$b.Replace($need,'            if(guest && !q.Attempted && now-q.At>=3.0 && ("CoopColdContractClickQA" in rootCold && rootCold.CoopColdContractClickQA.Done))')
    $source=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'src\scripts\coop_stock_location_contract_qa.nut')
    $td=Get-Item -LiteralPath (Join-Path $root.FullName 'scripts')
    foreach($item in $source,$td){
        for($n=$item;$n;$n=if($n -is [IO.FileInfo]){$n.Directory}else{$n.Parent}){if($n.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected stock contract fixture'}}
    }
    $into=Join-Path $td.FullName 'coop_stock_location_contract_qa.nut'
    if(Test-Path -LiteralPath $into){throw 'A prior stock contract fixture is already present'}
    if(!$DryRun){[IO.File]::Copy($source.FullName,$into,$false)}
}
$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing exact world click check hook'}
if($DryRun){'BB_COOP_WORLD_CLICK_OVERLAY_DRY=PASS';return}
[IO.File]::WriteAllText($f.FullName,$s.Replace($a,$b),[Text.UTF8Encoding]::new($false))
'BB_COOP_WORLD_CLICK_OVERLAY=PASS'
