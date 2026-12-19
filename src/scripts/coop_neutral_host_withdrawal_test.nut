foreach(path in ["coop_encounter_snapshot","coop_world_sync","coop_neutral_host_withdrawal"])
    dofile("src/scripts/"+path+".nut");
local captures=0, applies=0;
coop_retreat_world_settlement <- {
    function capture(rows,roster,role,battle)
    {++captures;return roster.Complete && role=="party_A" && battle=="2"?{Proof="own"}:null;},
    function applyOwn(p,proof,role,battle,roster)
    {if(proof!="own" || role!="party_A" || battle!="2")return null;++applies;return {Count=3};}
};
function new(p){local o=clone getroottable()[p.slice(8)];if("m" in o)o.m=clone o.m;return o;}
function need(v,m){if(!v)throw m;}
local shared="E1;seq=9;A=2,19707,1,0,B;B=2,19707,0,0,B";
local split="E1;seq=10;A=2,19707,1,0,A;B=3,19708,0,0,B";
local finished="E1;seq=11;A=0,0,0,0,A;B=3,19708,0,0,B";
local rt={Role="party_A",View=shared,Calls=0,function coopNativeLocalPartyId(){return this.Role;},
    function coopNativeSessionSeed(){return "23";},function coopNativePeerLink(){return "LIVE";},
    function coopNativeEncounterSnapshot(){return this.View;},
    function coopNativeFinalizeHostWorldAdmission(w){
        if(w!="complete|2|19707")return "REJECT";
        ++this.Calls;return "COMPLETED";}};
local npc={function getID(){return 19707;},function getFaction(){return 10;},
    function isAlive(){return true;},function isParty(){return true;},function isPlayerControlled(){return false;}};
local world={Target=npc,function getEntityByID(id){return id==19707?this.Target:null;}};
local pin={Role="party_A",Seed="23",Encounter="2",Opponent="19707",NPC=npc,Faction=10};
local tactical={Entities={Native=3,function isCombatFinished(){return true;},function getCombatResult(){return this.Native;}},
    Retreated={Complete=true},function getRetreatRoster(){return this.Retreated;}};
local rules={PlayerRetreated=3};
local x=new("scripts/coop_neutral_host_withdrawal");
need(!x.prepare(rt,pin,world,tactical,[],rules,100),"guest scope still active in same fight");
rt.View=split;tactical.Entities.Native=2;
need(!x.prepare(rt,pin,world,tactical,[],rules,100),"victory is not withdrawal");
tactical.Entities.Native=3;world.Target=clone npc;
need(!x.prepare(rt,pin,world,tactical,[],rules,100),"same ID does not authorize another NPC");
world.Target=npc;
need(x.validBalance(100) && x.validBalance(100.5) && !x.validBalance("100") &&
    !x.validBalance(-1.0) && !x.validBalance(1.0/0.0) && !x.validBalance(0.0/0.0),"only finite nonnegative native balances");
need(!x.prepare(rt,pin,world,tactical,[],rules,"100.25") && captures==0,"no coercion");
need(x.prepare(rt,pin,world,tactical,[],rules,100.25) && captures==1,"native withdrawal of own roster");
need(x.apply(rt,world,{},100)==null && rt.Calls==0,"no local settlement before exact native close");
need(x.close(rt,world) && !x.close(rt,world) && rt.Calls==1,"only the owned scope can close once");
need(x.apply(rt,world,{},100)==null,"wait for newer assignment");
rt.View=finished;
need(x.apply(rt,world,{},101)==null,"reject changed money");
need(x.apply(rt,world,{},100.0)==null,"reject a rounded balance");
need(x.apply(rt,world,{},100.25).Count==3 && x.apply(rt,world,{},100.25)==null && applies==1,
    "only own roster restored, other encounter still independent");
print("BB_COOP_NEUTRAL_HOST_WITHDRAWAL_SCOPE=PASS\n");