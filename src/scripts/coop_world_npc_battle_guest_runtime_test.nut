dofile("src/scripts/coop_world_npc_battle_guest_offer_test.nut");
dofile("src/scripts/coop_world_npc_battle_guest_runtime.nut");
local published=[], sent=[], decision=[], prep=0;
local ha={function coopNativeLocalPartyId(){return "party_A";},
    function coopNativeSessionSeed(){return "13";},function coopNativePeerLink(){return "LIVE";},
    function coopNativeWorldPhase(){return "WORLD";},
    function coopNativePublishNpcEntityStream(w){published.push(w);return "QUEUED:17";},
    function coopNativeDecideGuestWorldEncounter(w){decision.push(w);return "DISMISSED";}};
local gb={Active=false,function coopNativeLocalPartyId(){return "party_B";},
    function coopNativeSessionSeed(){return "13";},function coopNativePeerLink(){return "LIVE";},
    function coopNativeWorldPhase(){return "WORLD";},
    function coopNativePublishGuestTactical(w){sent.push(w);return "QUEUED";},
    function coopNativeEncounterSnapshot(){return this.Active?
        "E1;seq=18;A=0,0,0,0,A;B=23,71,0,0,B":"E1;seq=17;A=0,0,0,0,A;B=0,0,0,0,A";}};
local zone={function isValidTile(x,y){return true;},function getTime(){return {IsDaytime=true};},
    function getEntityByID(id){return {function isAlive(){return true;},function isParty(){return true;},
        function isInCombat(){return true;}};}};
function runtime(){local o=make("scripts/coop_world_npc_battle_guest_runtime");o.m=clone o.m;return o;}
local h=runtime(), b=runtime(),
    wq="WQ1;seed=13;rev=7;opponent=71;x=4;y=5;join=0;nonce=2";
need(h.configure(ha,zone,{}, {}) && b.configure(gb,zone,{},{}),"bind role and seed");
h.m.Codec.hostCohort<-function(rt,w,r,g){return {StockId=9,Parties=[71,72]};};
h.m.Codec.build=function(r,q,c,n){return "selected-field";};
h.m.Codec.finalize=function(rt,w,t,echo,g,c,n){need(t.Wire=="selected-field","unchanged field");return "23";};
b.m.Codec.resolve=function(w,r,world,t,c){
    return w=="selected-field" ? {Seed="13",Stock="9",Nonce="2",Opponent="71"}:null;
};
need(h.stageHost(wq,100) && b.stageGuest(wq,100),"same selected NPC enters handshake");
need(published.len()==1 && h.advanceHost("UNAVAILABLE",101)==null && decision.len()==0,"no world authority from transport ack");
local roster=[{}], ready=function(f,u){++prep;return f.Opponent=="71" && u.len()==1;};
need(b.advanceGuest("wrong",{},101,roster,ready)==null && prep==0,"bad proposal cannot trigger ready");
need(b.advanceGuest(published[0],{},101,roster,ready)==null && prep==1 && sent.len()==1,"guest prepared exact scene");
need(b.advanceGuest("UNAVAILABLE",{},102,roster,ready)==null && sent.len()==1,"no second publish or unassigned launch");
local result=h.advanceHost(sent[0],102);
need(result!=null && result.Encounter=="23" && result.Parties.len()==2 && h.advanceHost(sent[0],102)==null,
    "only one authorization for the verified fight");
gb.Active=true;
local admission=b.advanceGuest("UNAVAILABLE",{},103,roster,ready);
need(admission!=null && admission.Admission.Encounter=="23" &&
    admission.Own.len()==1 && b.advanceGuest("UNAVAILABLE",{},103,roster,ready)==null,"launch once after native assignment");
need(!b.stageGuest(wq,104),"repeat click nonce rejected");
print("BB_COOP_NPC_BATTLE_GUEST_RUNTIME_MODEL=PASS\n");