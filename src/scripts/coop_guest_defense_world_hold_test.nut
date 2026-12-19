dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_guest_defense_world_hold.nut");
function need(v,m){if(!v)throw m;}
local h=clone coop_guest_defense_world_hold;h.m=clone h.m;
h.new<-function(p){if(p!="scripts/coop_encounter_snapshot")throw p;return clone coop_encounter_snapshot;};
local ai={AI=true,Stops=0,m={StunTime=-900},function getID(){return 71;},function isAlive(){return true;},
    function isParty(){return true;},function isInCombat(){return false;},function isAttackableByAI(){return this.AI;},
    function setAttackableByAI(x){this.AI=x;},function setPath(v){++this.Stops;},function setDestination(v){++this.Stops;},
    function stun(n){this.m.StunTime=17+n;}};
local world={function getEntityByID(id){return id==71?ai:null;}};
local rt={View="E1;seq=7;A=0,0,0,0,A;B=4,71,0,0,B",
    function coopNativeLocalPartyId(){return "party_A";},function coopNativeSessionSeed(){return "13";},
    function coopNativePeerLink(){return "LIVE";},function coopNativeEncounterSnapshot(){return this.View;}};
local result={Seed="13",Enemy=ai,Opponent="71"};
need(!h.arm(rt,world,"5",result) && ai.AI,"unrelated scope untouched");
need(h.arm(rt,world,"4",result) && !ai.AI && ai.Stops==2 && h.blocks(rt,world,ai),"exact enemy held");
need(h.tick(rt,world)=="held" && ai.m.StunTime==18,"registered NPC cannot start another attack");
rt.View="UNAVAILABLE";need(h.tick(rt,world)=="unavailable" && !ai.AI,"missing view does not release");
rt.View="E1;seq=8;A=0,0,0,0,A;B=5,71,0,0,B";need(h.tick(rt,world)=="other-scope" && !ai.AI,"do not release into another scope");
rt.View="E1;seq=9;A=0,0,0,0,A;B=0,0,0,0,A";
need(h.tick(rt,world)=="released" && ai.AI && ai.m.StunTime==-900 && !h.blocks(rt,world,ai),
    "after the authoritative scope clears exact previous state is restored");
print("BB_COOP_GUEST_DEFENSE_WORLD_HOLD=PASS\n");
