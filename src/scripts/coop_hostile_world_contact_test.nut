dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_world_combat_admission.nut");
dofile("src/scripts/coop_hostile_troop_manifest.nut");
dofile("src/scripts/coop_hostile_world_contact.nut");
function factory(path){
    if(path=="scripts/coop_encounter_snapshot") return clone coop_encounter_snapshot;
    if(path=="scripts/coop_world_combat_admission") return clone coop_world_combat_admission;
    if(path=="scripts/coop_hostile_troop_manifest"){
        local m=clone coop_hostile_troop_manifest;
        m.new <- factory;
        return m;
    }
    throw "unexpected "+path;
}
function must(v,s){if(!v)throw s;}
function fixture()
{
    local m=clone coop_hostile_world_contact; m.m=clone m.m;
    m.Const <- {Faction={None=0},World={CombatSettings={CombatDistance=75}}};
    m.new <- factory;
    local town={Coords={X=14,Y=27},TacticalType=1,function getDistanceTo(t){return 1;}};
    local player={function isAlive(){return true;},function isPlayerControlled(){return true;},
        function getTile(){return town;}};
    local foeTile={Coords={X=13,Y=27},TacticalType=8};
    local v={ID=3,Variant=0,Row=2,Script="scripts/entity/tactical/enemies/bandit_thug"};
    local npc={m={OnCombatWithPlayerCallback=null},Faction=7,Distance=60,Hidden=false,Relation=false,Mob=[v],
        function isAlive(){return true;},function isParty(){return true;},function isLocation(){return false;},
        function isPlayerControlled(){return false;},function isAttackable(){return true;},
        function isDiscovered(){return true;},function isHiddenToPlayer(){return this.Hidden;},
        function isAlliedWithPlayer(){return this.Relation;},function getFaction(){return this.Faction;},
        function getStrength(){return 10;},function getID(){return 71;},function getTile(){return foeTile;},
        function getDistanceTo(p){return this.Distance;},function getTroops(){return this.Mob;}
    };
    local world={Registered=npc,State={function getPlayer(){return player;}},
        function getEntityByID(id){return id==71?this.Registered:null;},function isValidTile(x,y){return true;}};
    local rt={Role="party_A", Link="LIVE", View="E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A",
        function coopNativeLocalPartyId(){return this.Role;},function coopNativePeerLink(){return this.Link;},
        function coopNativeWorldPhase(){return "WORLD";},function coopNativeSessionSeed(){return "13";},
        function coopNativeEncounterSnapshot(){return this.View;}
    };
    local time={T=1.0,function getRealTimeF(){return this.T;}};
    local catalog=factory("scripts/coop_hostile_troop_manifest").localCatalog({Thug=v});
    return {M=m,NPC=npc,W=world,P=player,RT=rt,Time=time,Cat=catalog,Tile=foeTile};
}
function arm(f){return f.M.fromStockAttack(f.RT,f.W,f.Time,f.NPC,f.P,f.Cat);}
function take(f,doc){return f.M.take(f.RT,f.W,f.Time,doc);}
local f=fixture();
f.NPC.Distance=76; must(!arm(f),"approaching does not count");
f.NPC.Distance=60;f.NPC.Hidden=true;must(!arm(f),"hidden");f.NPC.Hidden=false;
f.NPC.Relation=true;must(!arm(f),"allied");f.NPC.Relation=false;
f.NPC.Faction=0;must(!arm(f),"marker");f.NPC.Faction=7;
f.NPC.m.OnCombatWithPlayerCallback=function(){};must(!arm(f),"scripted");f.NPC.m.OnCombatWithPlayerCallback=null;
f.RT.Role="party_B";must(!arm(f),"guest cannot originate stock attack");f.RT.Role="party_A";
f.W.Registered=clone f.NPC;must(!arm(f),"non-native actor");f.W.Registered=f.NPC;
must(arm(f) && !arm(f),"one authoritative contact");
local roster=f.M.m.Ticket.Roster;
must(take(f,"wrong")==null,"ack matches exact roster");
local result=take(f,roster);
must(result!=null && result.Opponent=="71" && result.TargetRole=="party_A" &&
    !result.PlayerInitiated && take(f,roster)==null,"defensive one-shot");
must(arm(f),"new contact");
f.Tile.Coords.X=12;must(take(f,roster)==null,"moved target");
f.Tile.Coords.X=13;must(arm(f),"new contact after move");
f.Time.T=7;must(take(f,roster)==null,"stale contact");
f.Time.T=8;must(arm(f),"new contact after expiry");
f.RT.View="E1;seq=2;A=0,0,0,0,A;B=35,71,1,0,B";
must(take(f,roster)==null,"already reserved for ally");
print("BB_COOP_HOSTILE_WORLD_CONTACT_PASS\n");

