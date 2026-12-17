function must(v,m){if(!v)throw m;}
foreach(n in ["wire","projection_wire","ledger","screen","phase","native_provider","live_bind"])
    dofile("src/scripts/coop_item_claim_"+n+".nut");
dofile("src/scripts/coop_item_trophy_split.nut");
dofile("src/scripts/coop_item_trophy_lifecycle.nut");
dofile("src/scripts/coop_item_trophy_screen_driver.nut");
local cmd=coop_item_claim_wire, codec=coop_item_trophy_split;
local serial=0, keys={};
foreach(i,p in codec.Paths) keys["scripts/items/"+p] <- i+1;
local factory=function(p){
    local i=keys[p]; return {ID="item"+i,Name="Trophy "+i,Hash=i,Instance=++serial,
        HP=4500,Cap=4500,Ammo=-1,AmmoCap=-1,Variant=0,Customized=false,
        getInstanceID=function(){return ""+this.Instance;}};
};
must(codec.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",factory,function(x){return clone x;},
  function(x,h,a){x.HP=h;x.Ammo=a;return true;}),"original test catalogue");
local stockScreen={m={JSHandle=true,Visible=false,Animating=false},
    isVisible=function(){return this.m.Visible;},isAnimating=function(){return this.m.Animating;},
    onQueryStatistics=function(){throw "native statistics unrelated";},
    show=function(){this.m.Visible=!this.HoldFade;}, loadItemLists=function(){return true;}};
::inherit <- function(path,o){
    if(path=="scripts/ui/screens/tactical/tactical_combat_result_screen")
        o.tactical_combat_result_screen <- stockScreen;
    else if(path=="scripts/coop_item_claim_ledger")
        o.coop_item_claim_ledger <- coop_item_claim_ledger;
    else throw "bad inheritance dependency";
    local parent=path=="scripts/coop_item_claim_ledger" ? coop_item_claim_ledger : stockScreen;
    local mem=clone parent.m;
    foreach(k,v in o.m) mem[k] <- v;
    o.m=mem; o.setdelegate(parent);
    return o;
};
dofile("src/scripts/coop_item_claim_production_ledger.nut");
dofile("src/scripts/coop_item_claim_result_screen.nut");
function fresh(_path)
{
    local o=clone getroottable()[_path.slice(8)];
    o.m=clone o.m;
    if(_path=="scripts/coop_item_claim_phase"){o.m.Stage={};o.m.Pending={};o.m.Left={party_A=false,party_B=false};}
    o.new <- function(path){return fresh(path);};
    return o;
}
local pipe=[{Inbox=[],Rev=20,Ack="20",Owed=null},{Inbox=[],Rev=100,Ack="100",Owed=null}];
local time=100.0, flags=[false,false], drop=[false,false], captures=[], driverRefs=[];
local qty=0;
local function mock(i,id,objects)
{
    local by=i==0?"party_A":"party_B", me=pipe[i], them=pipe[1-i];
    local state={Role=by,Encounter=id,Opponent="7",LocationResult=true,
      NativeLocationLoot={m={ItemsWritten=false,Captured={Items=objects}}},
      Flow={m={Closed=true,Applied=false,Result="WV1;id="+id,Ctx={Role=by,Encounter=id,Opponent="7"}}}};
    local root={Live=true,CoopScopedNative=state,WorldPhase="TACTICAL",
       coopNativeLocalPartyId=function(){return by;},coopNativeWorldPhase=function(){return this.WorldPhase;},
       coopNativePeerLink=function(){return this.Live ? "LIVE":"LOST";},coopNativeSessionSeed=function(){return "5";},
       coopNativeArmApplicationLane=function(m){return m=="BB-COOP-APPLICATION-LANE-1"?"READY":"REJECT";},
       coopNativePublishApplication=function(text){
           must(text.find("t|")==0 && me.Owed==null,"production lane stop-and-wait");
           me.Owed=""+(++me.Rev);them.Inbox.push(text.slice(2));return "QUEUED:"+me.Owed;},
       coopNativeTakeApplication=function(ch){
           must(ch=="t","native channel");return me.Inbox.len()==0 ? "UNAVAILABLE" : me.Inbox.remove(0);},
       coopNativeApplicationAcked=function(ch){must(ch=="t","ACK channel");return me.Ack;}};
    local loot={Items=[],isEmpty=function(){return this.Items.len()==0;},
        assign=function(x){this.Items=x;},isResizable=function(){return true;},
        getItemAtIndex=function(j){return {item=this.Items[j]};}};
    local stash={isResizable=function(){return false;},getNumberOfEmptySlots=function(){return 8;},
        hasEmptySlot=function(){return true;},getItems=function(){return [];},
        add=function(x){++qty;throw "must not deposit";}};
    local screen=fresh("scripts/coop_item_claim_result_screen");
    screen.HoldFade <- flags[i];
    screen.Stash <- stash;
    screen.UIDataHelper <- {convertStashToUIData=function(_d){return [];},
        convertCombatResultLootToUIData=function(){return loot.Items;}};
    local tactical={
        m={TacticalCombatResultScreen=screen,CombatResultLoot=loot,
            TacticalScreen={hide=function(){}},MenuStack={hasBacksteps=function(){return false;}},StrategicProperties=null},
        isInLoadingScreen=function(){return false;},
        tactical_combat_result_screen_onQueryCombatInformation=function(){return {result="win",loot=true,arena=false};},
        Tactical={Entities={getCombatResult=function(){return 1;}}},
        Const={Tactical={CombatResult={EnemyDestroyed=1,EnemyRetreated=2}},UI={Cursor={Hand=2}}},
        Tooltip={hide=function(){}},Cursor={setCursor=function(mode){}},Time={getRealTimeF=function(){return time;}},
        setInputLocked=function(v){},World={Assets={getStash=function(){return stash;}}}};
    local lc=fresh("scripts/coop_item_trophy_lifecycle"), newDriver=null;
    must(lc.configure(root,{Wire=cmd,Codec=codec,
        Victory=function(r,s){return s.Flow.m.Result=="WV1;id="+s.Encounter;},
        Agreement=function(r,s,scope,raw){return true;},
        Driver=function(scope,doc,rows,stock,ready){
            newDriver=fresh("scripts/coop_item_trophy_screen_driver");
            driverRefs.push(newDriver);
            if(!newDriver.configure(root,tactical,state,{
               Scope=scope,Document=doc,Codec=codec,Commands=cmd,Captured=stock,StageExit=ready}))
                return null;
            return newDriver;
        },
        Preflight=function(r,s,sc,items){
            if(drop[i])return null;
            captures.push({Role=by,Items=items});return {Board=sc.Board,N=items.len()};
        },
        ReadCommitted=function(sc){return null;},ReadPrior=function(k,role){return false;}
    }),"lifecycle configured");
    return {Root=root,State=state,LC=lc,Screen=screen,tick=function(){return lc.tick(root,state);}};
}
local goods=[factory("scripts/items/"+codec.Paths[0]),factory("scripts/items/"+codec.Paths[1])];
goods[0].HP=1769;
local a=mock(0,"6",goods),b=mock(1,"6",[]);
local offer=a.LC.stockDecision(a.Root,a.State);
must(a.LC.begin(a.Root,a.State,offer.Body) && b.LC.begin(b.Root,b.State,offer.Body),"production native adapters armed");
local function ack(i){local p=pipe[i];if(p.Owed!=null){p.Ack=p.Owed;p.Owed=null;}}
local function pump(_a,_b,_steps)
{
    for(local j=0;j<_steps;++j){ack(0);ack(1); _a.tick();_b.tick();}
}
pump(a,b,5);
must(driverRefs[0].m.PhaseSeen && driverRefs[1].m.PhaseSeen && captures.len()==0 && qty==0,"real Bind method without UI auto clicks");
local loot="tactical-combat-result-screen.found-loot", inv="tactical-combat-result-screen.stash";
a.Screen.onSwapItem([0,loot,null,inv]); b.Screen.onSwapItem([0,loot,null,inv]);
pump(a,b,9);
must(driverRefs[0].m.Plans.len()==1 && driverRefs[1].m.Plans.len()==0,"single winner across production facade");
b.Screen.onSwapItem([1,loot,null,inv]);pump(a,b,9);
must(driverRefs[1].m.Plans.len()==1 && captures.len()==0,"only plan after item actions");
a.Screen.onLeaveButtonPressed();pump(a,b,9);
must(a.tick()=="HOLD" && b.tick()=="HOLD" && captures.len()==0,"one explicit Leave insufficient");
b.Screen.onLeaveButtonPressed();pump(a,b,16);
must(a.tick()=="SHARED" && b.tick()=="SHARED" && captures.len()==2 && qty==0,"both explicit leave plus authenticated handoff");
must(captures[0].Items.len()==1 && captures[1].Items.len()==1 &&
    captures[0].Role!=captures[1].Role &&
    captures[0].Items[0].Serial!=captures[1].Items[0].Serial,"distinct world plan");
foreach(e in captures) if(e.Role=="party_A") must(e.Items[0].Object==goods[0],"stock native original identity");
a.Root.WorldPhase="WORLD";a.State.Returned <- true;a.State.Flow.m.Applied=true;
must(a.LC.takeWorldTicket(a.Root,a.State).N==1 && a.LC.takeWorldTicket(a.Root,a.State)==null &&
    !a.LC.retire(a.Root,a.State),"world ticket once, no disk claim");
flags[1]=true;
local c=mock(0,"8",goods),d=mock(1,"8",[]);offer=c.LC.stockDecision(c.Root,c.State);
must(c.LC.begin(c.Root,c.State,offer.Body) && d.LC.begin(d.Root,d.State,offer.Body),"fresh native phase");
pump(c,d,4);time+=13.0;d.tick();
must(driverRefs[3].m.Status=="FROZEN" && driverRefs[3].m.Refusal=="native-screen-timeout" &&
    driverRefs[3].m.Provider.m.Phase.m.C.Ui.m.Closed,"missing CEF freezes native intents");
c.Root.Live=false; c.tick();
must(driverRefs[2].m.Status=="FROZEN" && captures.len()==2,"link drop with no stash write");
print("BB_LOOT_PROD_SCREEN_DRIVER=PASS production_native_api stock_bind manual_two_leave single_winner paired_handoff missing_screen_freeze no_game_save\n");
