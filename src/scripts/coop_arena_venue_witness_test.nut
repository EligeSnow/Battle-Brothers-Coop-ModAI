dofile("src/scripts/coop_arena_venue_witness.nut");
dofile("src/scripts/coop_arena_native_entry.nut");
dofile("src/scripts/coop_standard_arena_offer.nut");
local w=coop_arena_venue_witness, keys=coop_standard_arena_offer, entry=coop_arena_native_entry;
local arena=true, tournament=false, distance=0;
local tile={Coords={X=18,Y=-3}}, resident={getDistanceTo=@(t) t==tile ? distance:99};
local city={isEnterable=@()true,getTile=@()tile,hasSituation=@(s) tournament,
    getBuilding=@(s) arena && s=="building.arena" ? {getID=@() "building.arena"}:null};
local localTown=city, state={getCurrentTown=@()localTown}, actor={getTile=@()resident};
local collar={getID=@() "accessory.arena_collar"}, alive=true, wearing=true;
local fighter={getID=@()99,isAlive=@()alive,getItems=@(){getItemAtSlot=@(i) wearing && i==17 ? collar:null}};
local roster=[fighter], world={getPlayerEntity=@()actor,getPlayerRoster=@(){getAll=@()roster}};
local rules={ItemSlot={Accessory=17}};
if(w.town(state,world,keys)!=keys.townKey(tile) || !w.slots(world,"party_B",[1],entry,rules))
    throw "guest local arena and collar verified without a guest contract";
arena=false;
if(w.town(state,world,keys)!=null) throw "city without a venue";
arena=true; tournament=true;
if(w.town(state,world,keys)!=null) throw "tournament not ordinary arena";
tournament=false; distance=2;
if(w.town(state,world,keys)!=null) throw "remote town not allowed";
distance=1; localTown=null;
if(w.town(state,world,keys)!=null) throw "local player left town";
if(w.slots(world,"party_B",[2],entry,rules) || w.slots(world,"party_B",[1,1],entry,rules))
    throw "no remote or duplicate fighter";
wearing=false;
if(w.slots(world,"party_B",[1],entry,rules)) throw "no native collar";
wearing=true; alive=false;
if(w.slots(world,"party_A",[1],entry,rules)) throw "no deceased fighter";
print("BB_COOP_ARENA_VENUE_WITNESS=PASS\n");