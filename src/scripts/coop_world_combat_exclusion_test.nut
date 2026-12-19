foreach(name in ["coop_encounter_snapshot","coop_world_sync","coop_world_combat_exclusion"])
    dofile("src/scripts/"+name+".nut");
function make(path){local o=clone getroottable()[path.slice(8)];if("m" in o)o.m=clone o.m;o.new<-make;return o;}
function need(v,m){if(!v)throw m;}
local h=make("scripts/coop_world_combat_exclusion");
local r={Role="party_A",Seed="13",View="E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A",
    function coopNativeLocalPartyId(){return this.Role;},function coopNativeSessionSeed(){return this.Seed;},
    function coopNativeEncounterSnapshot(){return this.View;}};
function npc(id){return {m={},function getID(){return id;},function isAlive(){return true;},function isParty(){return true;},
    function isLocation(){return false;},function isPlayerControlled(){return false;}};}
local enemy=npc(71),garrison=npc(72),other=npc(73),mirror=npc(99);
mirror.m.HostObservation<-71;
local world={function getEntityByID(id){
    if(id==71)return enemy;if(id==72)return garrison;if(id==73)return other;if(id==99)return mirror;return null;}};
need(!h.blocksEntity(r,world,enemy) && !h.blocksEntity(r,world,garrison),"NPC-only scene remains open");
r.View="E1;seq=2;A=4,71,0,0,A;B=0,0,0,0,A";
need(h.blocksEntity(r,world,enemy) && !h.blocksEntity(r,world,garrison),"host-only prevents interference");
r.View="E1;seq=3;A=0,0,0,0,A;B=5,71,0,0,B";
need(h.blocksEntity(r,world,enemy),"guest-only prevents interference");
r.View="E1;seq=4;A=6,71,0,0,A;B=6,71,2,4,A";
need(h.blocksEntity(r,world,enemy),"both companies share one exclusion");
r.View="E1;seq=5;A=7,71,0,0,A;B=8,73,0,0,B";
need(h.blocksEntity(r,world,enemy) && h.blocksEntity(r,world,other),"two independent battles retain both opponents");
r.View="UNAVAILABLE";need(h.blocksEntity(r,world,enemy),"transport gap cannot reopen a battle");
r.View="E1;seq=4;A=6,71,0,0,A;B=6,71,2,4,A";
need(h.blocksEntity(r,world,other),"old snapshot cannot release another enemy");
r.View="E1;seq=6;A=0,0,0,0,A;B=8,73,0,0,B";
need(!h.blocksEntity(r,world,enemy) && h.blocksEntity(r,world,other),"only settled enemy reopens");
r.Role="party_B";
r.View="E1;seq=7;A=0,0,0,0,A;B=9,71,0,0,B";
need(h.blocksEntity(r,world,mirror) && !h.blocksEntity(r,world,enemy),"guest identifies host enemy by marker, not local numeric collision");
r.Seed="14";r.View="UNAVAILABLE";need(!h.blocksEntity(r,world,mirror),"do not carry reservations across sessions");
print("BB_COOP_NPC_BATTLE_EXCLUSION=PASS\n");
