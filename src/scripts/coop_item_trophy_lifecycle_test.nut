function must(v,m){if(!v)throw m;}
dofile("src/scripts/coop_item_trophy_lifecycle.nut");
dofile("src/scripts/coop_item_claim_wire.nut");
dofile("src/scripts/coop_item_trophy_split.nut");
local proto=coop_item_trophy_lifecycle, codec=coop_item_trophy_split, wire=coop_item_claim_wire;
local keys={}, n=0;
foreach(i,p in codec.Paths) keys["scripts/items/"+p] <- i+1;
local factory=function(path){
    local i=keys[path];return {ID="item"+i,Name="Trophy "+i,Hash=i,Instance=++n,HP=4500,Cap=4500,Ammo=-1,
        AmmoCap=-1,Variant=0,Customized=false};
};
must(codec.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",factory,function(x){return clone x;},
  function(x,h,a){x.HP=h;x.Ammo=a;return true;}),"unit catalogue only");
local goods=[factory("scripts/items/"+codec.Paths[0]),factory("scripts/items/"+codec.Paths[1])];
goods[0].HP=3369;
local unknown={ID="modded"}, journal={}, attest=[], hdata=[], drivers=[];
local writes=0, preflightCount=0, proofReady=false, vote=true, priorKnown=true, loss=false;
local function mock(role,id,site,objects)
{
    local state={Role=role,Encounter=id,Opponent=site,LocationResult={},
        Flow={m={Closed=true,Applied=false,Result="WV1;id="+id}},
        NativeLocationLoot={m={Captured={Items=objects},ItemsWritten=false}}};
    local root={CoopScopedNative=state,Phase="TACTICAL",
       coopNativeLocalPartyId=function(){return role;},coopNativeWorldPhase=function(){return this.Phase;},
       coopNativePeerLink=function(){return loss ? "LOST" : "LIVE";},coopNativeSessionSeed=function(){return "5";}};
    return {Root=root,State=state};
}
local function engine(_root)
{
    local lc=clone proto;lc.m=clone lc.m;
    must(lc.configure(_root,{Wire=wire,Codec=codec,
        Victory=function(r,s){return s.Flow.m.Result=="WV1;id="+s.Encounter;},
        Agreement=function(r,s,scope,raw){attest.push(raw);return vote;},
        Driver=function(scope,doc,rows,stock,ready){
            local driver={ Exit=false, Left=false, Handoffs=false,Hook=ready,Scope=scope,Stock=stock,Rows=rows,
                confirmedPlayerLeave=function(r,s){return this.Left;},
                confirmedHandoffs=function(r,s){return this.Handoffs;},
                tick=function(r,s){return this.Exit?"READY":"WAIT";}};
            drivers.push(driver);return driver;
        },
        Preflight=function(r,s,sc,items){
            ++preflightCount;hdata.push(items);return {Board=sc.Board,N=items.len()};
        },
        ReadCommitted=function(sc){return proofReady && sc.Board in journal ? journal[sc.Board] : null;},
        ReadPrior=function(k,role){return priorKnown ? k=="5:99" : null;}
    }),"production lifecycle");
    return lc;
}
local h=mock("party_A","6","7",goods), host=engine(h.Root);
local b=mock("party_B","6","7",[]), guest=engine(b.Root);
local cap=host.stockDecision(h.Root,h.State);
must(cap!=null && cap.Captured.Objects[0]==goods[0] && cap.Captured.Rows[0].HP==3369 &&
    guest.stockDecision(b.Root,b.State)==null,"live host rows, no guest synthesis");
vote=false;
must(!host.begin(h.Root,h.State,cap.Body) && host.tick(h.Root,h.State)=="HOLD","need agreement");
vote=true;
must(host.begin(h.Root,h.State,cap.Body) && guest.begin(b.Root,b.State,cap.Body),"paired board");
local dh=drivers[0], dg=drivers[1];
must(dg.Stock==null && dh.Stock.Objects[0]==goods[0] && host.tick(h.Root,h.State)=="HOLD" &&
    guest.tick(b.Root,b.State)=="HOLD" && !host.takeStockExit(h.Root,h.State),"never stock fallback for armed board");
local function plan(object,n,role,board) {return {Token=board+":"+role+":"+n+":1",Plan={Object=object,Serial=n}};}
local ph=plan(goods[0],1,"party_A","5:6:7"), guestObject=clone goods[1];guestObject.Instance=999;
local pg=plan(guestObject,2,"party_B","5:6:7");
dh.Left=true; dg.Left=true;
must(dh.Hook(h.Root,h.State,[ph]) && dg.Hook(b.Root,b.State,[pg]) && writes==0 &&
    hdata[0][0].Object==goods[0] && hdata[1][0].Object==guestObject,"per-role preflight actual owner source");
must(host.tick(h.Root,h.State)=="HOLD" && guest.tick(b.Root,b.State)=="HOLD","not before both checked final handoffs");
dh.Handoffs=true;dg.Handoffs=true;dh.Exit=true;dg.Exit=true;
must(host.tick(h.Root,h.State)=="SHARED" && guest.tick(b.Root,b.State)=="SHARED","exact bridge READY");
must(host.takeWorldTicket(h.Root,h.State)==null,"tactical can't consume");
h.Root.Phase="WORLD";h.State.Returned <- true;h.State.Flow.m.Applied=true;
b.Root.Phase="WORLD";b.State.Returned <- true;b.State.Flow.m.Applied=true;
must(host.takeWorldTicket(h.Root,h.State).N==1 && guest.takeWorldTicket(b.Root,b.State).N==1 &&
    host.takeWorldTicket(h.Root,h.State)==null && guest.takeWorldTicket(b.Root,b.State)==null,"exact once world tickets");
must(!host.retire(h.Root,h.State) && !guest.retire(b.Root,b.State),"no journal proof no reset");
proofReady=true;
journal["5:6:7"] <- {Board="5:6:7",Role="party_A",Sequence="21",Victory=h.State.Flow.m.Result,Tokens=[ph.Token],Paired=true};
must(host.retire(h.Root,h.State) && !host.retire(h.Root,h.State) && host.m.Active==null,"close once");
journal["5:6:7"].Role="party_B";journal["5:6:7"].Tokens=[pg.Token];
must(guest.retire(b.Root,b.State) && !host.begin(h.Root,h.State,cap.Body),"old replay");
h.State.Opponent="99";
must(!host.begin(h.Root,h.State,host.stockDecision(h.Root,h.State).Body),"old encounter another site");
local next=mock("party_A","8","9",[goods[0],unknown]);h.Root.CoopScopedNative=next.State;
local skip=host.stockDecision(h.Root,next.State);
must(skip.Body=="LTN1;seed=5;battle=8;site=9;reason=unsupported" && skip.Captured==null,"don't share partial pile");
priorKnown=false;must(!host.begin(h.Root,next.State,skip.Body),"unknown journal deny");priorKnown=true;
must(host.begin(h.Root,next.State,skip.Body) && host.takeStockExit(h.Root,next.State) &&
    !host.takeStockExit(h.Root,next.State) && hdata.len()==2,"explicit stock single exit");
local bad=mock("party_A","12","1",[goods[0]]);h.Root.CoopScopedNative=bad.State;
must(host.begin(h.Root,bad.State,host.stockDecision(h.Root,bad.State).Body),"fresh real battle");
local db=drivers.top(), copy=clone goods[0]; copy.Instance=1001;
db.Left=true;
must(!db.Hook(h.Root,bad.State,[plan(copy,1,"party_A","5:12:1")]) && host.tick(h.Root,bad.State)=="HOLD",
    "host may not substitute lookalike");
local other=mock("party_A","13","2",[goods[0]]), second=engine(other.Root);
must(second.begin(other.Root,other.State,second.stockDecision(other.Root,other.State).Body),"loss scenario setup");
loss=true;
must(second.tick(other.Root,other.State)=="HOLD" && second.m.Active.Status=="FROZEN","link loss sticky");
loss=false;
must(second.tick(other.Root,other.State)=="HOLD" && !second.takeStockExit(other.Root,other.State),"no switch after link loss");
print("BB_LOOT_PROD_LIFECYCLE=PASS actual_stock_capture no_partial_replacement explicit_exit one_world_ticket paired_durable_close replay_loss_safe\n");
