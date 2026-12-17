function must(v,m){if(!v)throw m;}
foreach(n in ["wire","ledger","screen","phase","live_bind"]) dofile("src/scripts/coop_item_claim_"+n+".nut");
dofile("src/scripts/coop_item_trophy_split.nut");
local cmd=coop_item_claim_wire, codec=coop_item_trophy_split;
local serial=0, keys={}, reused=null, ctorWrites=0, resultQueries=0, shows=0;
foreach(i,p in codec.Paths) keys["scripts/items/"+p] <- i+1;
local factory=function(p){
    local i=keys[p]; if(reused!=null) return reused;
    return {ID="item"+i,Name="Trophy "+i,Hash=i,Instance=++serial,
        HP=4500,Cap=4500,Ammo=-1,AmmoCap=-1,Variant=0,Customized=false,
        getInstanceID=function(){return this.Instance;}};
};
must(codec.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",factory,function(x){return clone x;},
  function(x,h,a){++ctorWrites;x.HP=h;x.Ammo=a;return true;}),"real contract codec");
local goods=[factory("scripts/items/"+codec.Paths[0]),factory("scripts/items/"+codec.Paths[1])];
goods[0].HP=1337;goods[1].HP=2611;
local rows=codec.capture(goods).Rows, offer=codec.encode("5","6","7",rows);
local parentScreen={m={},onSwapItem=function(_d){return "vanilla";},
    onQueryStatistics=function(){throw "native statistics side effects";},
    onLootAllItemsButtonPressed=function(){throw "raw loot";},onDestroyItem=function(_d){throw "raw discard";},
    onLeaveButtonPressed=function(){throw "raw exit";},
    isVisible=function(){return false;},isAnimating=function(){return false;},
    loadItemLists=function(){return true;}, show=function(){++shows; return true;}};
::inherit <- function(path,o){must(path=="scripts/ui/screens/tactical/tactical_combat_result_screen","screen made native");
    o.setdelegate(parentScreen); o.tactical_combat_result_screen <- parentScreen; return o;};
dofile("src/scripts/coop_item_claim_result_screen.nut");
local function cloneByPath(path)
{
    local o=clone getroottable()[path.slice("scripts/".len())];
    o.m=clone o.m;
    if(path=="scripts/coop_item_claim_phase"){o.m.Stage={};o.m.Pending={};o.m.Left={party_A=false,party_B=false};}
    return o;
}
local function setup(role)
{
    local bind=clone coop_item_claim_live_bind;bind.m=clone bind.m;
    bind.new <- function(path){return cloneByPath(path);};
    local cfg={Role=role,Seed="5",Battle="6",Site="7",Codec=codec,Commands=cmd,
        OwnedObjects=role=="party_A"?goods:[],Capacity=function(_r,_i){return true;},Stage=function(_g){throw "never stage during view";}};
    must(bind.configure("BB-COOP-ITEM-CLAIM-LIVE-BIND-QA-1",cfg),"configured");
    return bind;
}
local function engine(_native)
{
    local loot={Items=[],isEmpty=function(){return this.Items.len()==0;},
        assign=function(x){this.Items=x;},isResizable=function(){return true;},
        getItemAtIndex=function(j){return {item=this.Items[j]};}};
    local s=cloneByPath("scripts/coop_item_claim_result_screen");
    s.m.JSHandle <- true;
    local e={ Locked=false, hidden=false,
        m={TacticalCombatResultScreen=s,CombatResultLoot=loot,
            TacticalScreen={hide=function(){}},MenuStack={hasBacksteps=function(){return false;}},StrategicProperties=null},
        isInLoadingScreen=function(){return false;},
        tactical_combat_result_screen_onQueryCombatInformation=function(){
            ++resultQueries; return {result="win",loot=true,arena=false};},
        Tactical={Entities={getCombatResult=function(){return _native;}}},
        Const={Tactical={CombatResult={EnemyDestroyed=1,EnemyRetreated=2}},UI={Cursor={Hand=2}}},
        Tooltip={hide=function(){}},Cursor={setCursor=function(mode){must(mode==2,"native cursor");}},
        setInputLocked=function(v){this.Locked=v;},
        onBattleEnded=function(){throw "no stock ending";},
        gatherBrothers=function(v){throw "no stock stats";},
        gatherLoot=function(){throw "no stock auto loot";},
        Stash={add=function(x){throw "no campaign stash";}}};
    return e;
}
local function state(role)
{
    return {Role=role,Encounter="6",Opponent="7",LocationResult=true,
      Flow={m={Closed=true,Result="WV1",Ctx={Role=role,Encounter="6",Opponent="7"}}}};
}
local a=setup("party_A"), b=setup("party_B"), h=engine(1), g=engine(2);
local noop=function(_x){return true;};
must(a.bind(engine(3),state("party_A"),offer,rows,noop,noop)==null && resultQueries==0,"reject loss before stock query");
reused=goods[0];
must(a.bind(h,state("party_A"),offer,rows,noop,noop)==null && ctorWrites==0 && shows==0,"reject stock alias without altering actual trophy");
reused=null;
local ap=a.bind(h,state("party_A"),offer,rows,noop,noop),bp=b.bind(g,state("party_B"),offer,rows,noop,noop);
must(ap!=null && bp!=null && shows==2 && h.Locked && g.Locked && ctorWrites==4,"stock show both and no native side effects");
local av=h.m.CombatResultLoot.Items,bv=g.m.CombatResultLoot.Items;
must(av.len()==2 && bv.len()==2 && av[0]!=goods[0] && av[0]!=bv[0] &&
    av[0].HP==1337 && bv[0].HP==1337 && goods[0].HP==1337,"display ownership and exact condition");
must(h.m.TacticalCombatResultScreen.onQueryStatistics().len()==0,"no gather stats");
must(a.bind(h,state("party_A"),offer,rows,noop,noop)==null && shows==2,"bind exactly once");
print("BB_LOOT_LIVE_BIND_QA=PASS native_show_contract validated_victory distinct_exact_displays no_stock_side_effects\n");
