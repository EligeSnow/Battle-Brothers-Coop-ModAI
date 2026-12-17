function assertQ(v,m){if(!v)throw m;}
foreach(n in ["wire","projection_wire","ledger","screen","phase","native_provider"])
    dofile("src/scripts/coop_item_claim_"+n+".nut");
dofile("src/scripts/coop_item_trophy_split.nut");
local cmd=coop_item_claim_wire, proj=coop_item_claim_projection_wire, codec=coop_item_trophy_split;
assertQ(proj.configure(cmd),"projection");
local serial=0, keys={};
foreach(i,p in codec.Paths) keys["scripts/items/"+p] <- i+1;
local factory=function(p){
    local i=keys[p]; return {ID="item"+i,Name="Trophy "+i,Hash=i,Instance=++serial,
        HP=4500,Cap=4500,Ammo=-1,AmmoCap=-1,Variant=0,Customized=false};
};
assertQ(codec.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",factory,function(x){return clone x;},
  function(x,h,a){x.HP=h;x.Ammo=a;return true;}),"real ITL1 codec");
local goods=[factory("scripts/items/"+codec.Paths[0]),factory("scripts/items/"+codec.Paths[1])];
local offer=codec.encode("5","6","7",codec.capture(goods).Rows);
local pipe=[{Inbox=[],Rev=20,Ack="20",Owed=null},{Inbox=[],Rev=100,Ack="100",Owed=null}];
local time=100.0, now=function(){return time;}, failHandoffB=false;
local hand=[0,0], stages=[0,0], plans=[null,null], screen=[null,null], phases=[null,null];
local function native(i)
{
    local me=pipe[i], them=pipe[1-i], by=i==0?"party_A":"party_B";
    return { Live=true, coopNativeSessionSeed=function(){return "5";}, coopNativeLocalPartyId=function(){return by;},
        coopNativePeerLink=function(){return this.Live ? "LIVE":"DEAD";},
        coopNativeArmApplicationLaneQA=function(m){return m=="BB-COOP-APPLICATION-LANE-QA-1"?"READY":"REJECT";},
        coopNativePublishApplicationQA=function(data){
            assertQ(data.find("t|")==0 && me.Owed==null,"one flight");
            local d=data.slice(2);
            me.Owed=""+(++me.Rev); them.Inbox.push(d);
            return "QUEUED:"+me.Owed;},
        coopNativeTakeApplicationQA=function(ch){
            assertQ(ch=="t","inbound lane");
            return me.Inbox.len()==0 ? "UNAVAILABLE" : me.Inbox.remove(0);},
        coopNativeApplicationAckedQA=function(ch){
            assertQ(ch=="t","ACK lane");return me.Ack;}};
}
local function ack(i) { local me=pipe[i]; if(me.Owed!=null){me.Ack=me.Owed;me.Owed=null;} }
local function instance(i)
{
    local provider=clone coop_item_claim_native_provider; provider.m=clone provider.m;
    local by=i==0?"party_A":"party_B", root=native(i);
    local ctx={Role=by,Encounter="6",Opponent="7",Flow={m={Closed=true,Result="WV1",
        Ctx={Role=by,Encounter="6",Opponent="7"}}}};
    local bind=function(_t,s,raw,rows,emit,publish){
        local ph=clone coop_item_claim_phase;ph.m=clone ph.m;
        ph.m.Pending={};ph.m.Stage={};ph.m.Left={party_A=false,party_B=false};
        local ui=clone coop_item_claim_screen;ui.m=clone ui.m;
        local ledger=null;
        if(i==0)
        {
            ledger=clone coop_item_claim_ledger;ledger.m=clone ledger.m;
            assertQ(ledger.arm("BB-COOP-ITEM-CLAIMS-PROTOTYPE-1",codec,"5","6","7",raw),"arm phase ledger");
        }
        local list={Items=null,assign=function(x){this.Items=x;},getItemAtIndex=function(j){return {item=this.Items[j]};}};
        local displays=[{getInstanceID=function(){return 10;}},{getInstanceID=function(){return 20;}}],
              initial=[];foreach(x in rows)initial.push({Serial=x.Serial,Status="AVAILABLE",Owner=null});
        assertQ(ui.arm("BB-COOP-ITEM-CLAIM-SCREEN-QA-1","5:6:7",by,displays,list,
            ph.pick.bindenv(ph),ph.leave.bindenv(ph)),"bind actual adapter");
        assertQ(ui.showSnapshot({Board="5:6:7",Revision=0,Slots=initial}),"init view");
        local cfg={Role=by,Seed="5",Battle="6",Site="7",Wire=cmd,Ui=ui,Ledger=ledger,
            Capacity=function(_r,_s){return true;},Stage=function(x){++stages[i];return {Code="COMMITTED",Plan=x.Serial};},
            Emit=emit,Publish=publish,Refresh=function(v,f){ui.showSnapshot(v);if(f!=null)ui.hostFinal(f);}};
        assertQ(ph.arm("BB-COOP-ITEM-CLAIM-PHASE-QA-1",s.Flow,cfg),"phase armed");
        screen[i]=ui; phases[i]=ph;
        return ph;
    };
    local cfg={Role=by,Seed="5",Battle="6",Site="7",Codec=codec,Commands=cmd,Projection=proj,
        Manifest=i==0?offer:null,Bind=bind,Now=now,HandOff=function(_r,_s,_p){
            ++hand[i]; plans[i]=_p; return i==0 || !failHandoffB;
        }};
    assertQ(provider.configure("BB-COOP-ITEM-CLAIM-NATIVE-QA-1",root,cfg),"provider configured");
    return {P=provider,R=root,S=ctx,tick=function(){return this.P.tick(this.R,null,this.S);}};
}
local a=instance(0),b=instance(1), stash={hasEmptySlot=function(){return true;}};
local loot="tactical-combat-result-screen.found-loot", inv="tactical-combat-result-screen.stash";
assertQ(a.tick()=="WAIT" && b.tick()=="WAIT" && screen[0]!=null && screen[1]!=null,"native manifest");
assertQ(screen[0].swap([0,loot,null,inv],stash)=="PENDING" && screen[1].swap([0,loot,null,inv],stash)=="PENDING","same ordinal race");
assertQ(b.tick()=="WAIT" && a.tick()=="WAIT" && pipe[0].Inbox.len()==1 && pipe[0].Owed!=null,"early guest ignored while manifest outstanding");
function cycle(_a,_b,_n) {
  for(local i=0;i<_n;++i){ack(0);ack(1); assertQ(_a.tick()!="FROZEN" && _b.tick()!="FROZEN","native progress");}
}
cycle(a,b,7);
assertQ(stages[0]==1 && stages[1]==0 && screen[1].m.Pending==null && hand[0]==0,"single winner no prepare to loser");
assertQ(screen[1].swap([1,loot,null,inv],stash)=="PENDING","other ordinal");
cycle(a,b,7);
assertQ(stages[1]==1 && hand[1]==0,"guest only staged");
assertQ(screen[0].requestLeave() && screen[1].requestLeave(),"two local asks");
for(local j=0;j<20 && (a.P.m.Flight==null || a.P.m.Flight.Kind!="both");++j)cycle(a,b,1);
assertQ(a.P.m.Flight!=null && a.P.m.Flight.Kind=="both" && a.tick()=="WAIT" && hand[0]==0,"host exact Both ack required");
ack(0);ack(1);assertQ(a.tick()=="WAIT" && b.tick()=="WAIT" && hand[0]==1 && hand[1]==1,"local handoff does not imply paired exit");
assertQ(plans[0].len()==1 && plans[0][0].Plan==1 && plans[1].len()==1 && plans[1][0].Plan==2,"per-owner exact plan");
cycle(a,b,5); assertQ(a.tick()=="READY" && b.tick()=="READY" && hand[0]==1 && hand[1]==1,"paired handoff once");
local timeout=instance(0);
assertQ(timeout.tick()=="WAIT" && pipe[0].Owed!=null,"missing outbound ACK starts pending");
time+=21.0;
assertQ(timeout.tick()=="FROZEN" && hand[0]==1,"manifest ACK timeout fail closed");
ack(0); pipe[1].Inbox.clear();
local cut=instance(1);
assertQ(cut.tick()=="WAIT","waiting manifest");
time+=26.0;
assertQ(cut.tick()=="FROZEN" && hand[1]==1,"manifest receive timeout fail closed");
local late=instance(1);pipe[1].Inbox.push("ITP1;wrong");
assertQ(late.tick()=="FROZEN" && hand[1]==1,"reject out of order projection");
local nextA=instance(0),nextB=instance(1);
failHandoffB=true;
assertQ(nextA.tick()=="WAIT" && nextB.tick()=="WAIT","second manifest");
assertQ(screen[0].requestLeave() && screen[1].requestLeave(),"both done");
for(local j=0;j<20 && nextB.P.m.Status!="FROZEN";++j)
{
    ack(0);ack(1);
    nextA.tick();nextB.tick();
}
assertQ(nextB.P.m.Status=="FROZEN" && hand[1]==2 && nextB.tick()=="FROZEN" && hand[1]==2,
    "ambiguous handoff never READY or retried");
ack(0);ack(1);assertQ(nextA.tick()=="WAIT" && hand[0]==2,"peer cannot exit when other handoff failed");
time+=21.0;assertQ(nextA.tick()=="FROZEN","peer timeout after failed handoff");
print("BB_LOOT_NATIVE_PROVIDER_QA=PASS strict_lane_wire delayed_exact_acks paired_claims checked_once_handoff timeout_safe\n");