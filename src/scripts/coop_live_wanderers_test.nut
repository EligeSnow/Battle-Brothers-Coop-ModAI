// Run from the project directory with a Squirrel CLI. All game objects are stubs.
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_world_sync.nut");
dofile("src/scripts/coop_live_wanderers.nut");
Const <- {Faction={None=0},FactionType={Beasts=4},World={FootprintsType={CityState=2,Nobles=1,Militia=5}}};
function new(path)
{
    if (path == "scripts/coop_encounter_snapshot") return clone coop_encounter_snapshot;
    if (path == "scripts/coop_world_sync") return clone coop_world_sync;
    throw "unexpected test script "+path;
}
function createVec(x,y) {return {X=x,Y=y};}
function requireTrue(ok,label) {if (!ok) throw label;}

local a={ID=1,Coords={X=1,Y=0},Pos={X=10,Y=0},IsDiscovered=true};
local b={ID=2,Coords={X=2,Y=0},Pos={X=20,Y=0},IsDiscovered=true};
local fog={ID=3,Coords={X=3,Y=0},Pos={X=30,Y=0},IsDiscovered=false};
local tiles=[null,a,b,fog];
local manager={
    Factions=null, Types={ [8]=1,[9]=2,[10]=4 },
    function getFactions(){return this.Factions;},
    function getFaction(id){local t=this.Types; return id in t ? {Type=t[id],getType=function(){return this.Type;}} : null;}
};
local world={
    FactionManager=manager,Tiles=tiles,Spawned=0,Real={},EntityManager={Mercenaries=[],function getMercenaries(){return this.Mercenaries;}},
    function isValidTile(x,y){return x >= 1 && x <= 3 && y == 0;},
    function getTile(x,y){return this.Tiles[x];},
    function getEntityByID(id){return id in this.Real ? this.Real[id] : null;},
    function spawnEntity(script,c)
    {
        if (script != "scripts/coop_wanderer_marker") throw "unexpected marker type";
        ++this.Spawned;
        local w=this;
        return {
            Tile=w.getTile(c.X,c.Y), Family=0, Live=true,
            function bindObservation(id,f){this.Family=f;return true;},
            function getObservationFamily(){return this.Family;},
            function getTile(){return this.Tile;},
            function isAlive(){return this.Live;},
            function die(){this.Live=false;},
            function setPos(pos){this.Tile=w.getTile((pos.X/10).tointeger(),0);}
        };
    }
};
function unit(id, tile, faction, allied=false, hidden=false)
{
    return {
        ID=id,Tile=tile,Faction=faction,Allied=allied,Hidden=hidden,Trail=0,Mercenary=false,
        function getFootprintType(){return this.Trail;},
        function getFlags(){local value=this.Mercenary;return {function get(k){return k=="IsMercenaries" && value;}};},
        function getID(){return this.ID;}, function getTile(){return this.Tile;},
        function isAlive(){return true;},function isParty(){return true;},function isLocation(){return false;},
        function isPlayerControlled(){return false;},function getVisibilityMult(){return 1.0;},
        function getFaction(){return this.Faction;},function isAlliedWithPlayer(){return this.Allied;},
        function isAttackable(){return true;},function isDiscovered(){return true;},
        function isHiddenToPlayer(){return this.Hidden;}
    };
}
local bandits=unit(11,a,8), neutral=unit(12,b,9,true), beasts=unit(13,a,10),
      hidden=unit(14,b,10,false,true), remoteFog=unit(15,fog,10);
manager.Factions=[{getUnits=function(){return [beasts,hidden,neutral,bandits,remoteFog,beasts];}}];
local tx=clone coop_live_wanderers; tx.m=clone tx.m;
local rx=clone coop_live_wanderers; rx.m=clone rx.m;
requireTrue(tx.configure("123") && rx.configure("123"),"configure");

local root={
    Wire=null, Sent=0, Allowed=true,
    function coopNativePublishHostileMap(doc)
    {
        if (!this.Allowed) return "REJECT";
        this.Wire=doc; ++this.Sent; return "QUEUED";
    }
};
requireTrue(tx.publish(root,world),"publish");
local first=root.Wire;
requireTrue(first == "HM1;seq=1;seed=123;count=4;11,1,0,1;12,2,0,2;13,1,0,3;15,3,0,3","host sorted, deduped, filters hidden");
requireTrue(tx.publish(root,world) && root.Sent == 1,"unchanged stream not published");
world.Real[12] <- neutral;
requireTrue(rx.draw(first,world),"draw");
requireTrue(rx.m.Markers.len()==2 && !(12 in rx.m.Markers) && !(15 in rx.m.Markers),"no native duplicate or fog reveal");
local marker=rx.m.Markers[11];
requireTrue(rx.draw(first,world) && world.Spawned==2,"idempotent");
bandits.Tile=b;
root.Allowed=false;
requireTrue(!tx.publish(root,world) && tx.m.Sequence==1,"failed send preserves sequence");
root.Allowed=true;
requireTrue(tx.publish(root,world) && tx.m.Sequence==2 && rx.draw(root.Wire,world),"movement snapshot");
requireTrue(rx.m.Markers[11]==marker && marker.getTile().ID==b.ID,"marker reused on movement");
requireTrue(!rx.draw(first,world),"stale rejected");
requireTrue(!rx.draw("HM1;seq=2;seed=123;count=0",world),"same-revision change rejected");
requireTrue(!rx.draw("HM1;seq=3;seed=124;count=0",world),"session mismatch rejected");
requireTrue(!rx.draw("HM1;seq=3;seed=123;count=1;11,2,0,8",world),"family rejected");
requireTrue(!rx.draw("HM1;seq=3;seed=123;count=1;11,4,0,1",world),"bad coordinate rejected");
requireTrue(!rx.draw("HM1;seq=3;seed=123;count=2;11,2,0,1;11,1,0,3",world),"duplicate ID rejected");
requireTrue(rx.detachBeforeSave() && !marker.isAlive() && rx.m.Markers.len()==0,"detached before save");
requireTrue(rx.draw(root.Wire,world) && rx.m.Markers.len()==2,"reattach from same revision after save");
manager.Factions=[];
requireTrue(tx.publish(root,world) && rx.draw(root.Wire,world) && rx.m.Markers.len()==0,"empty snapshot removes observations");
local merc=unit(110,b,9,true), city=unit(111,a,9,true),
      noble=unit(112,b,9), militia=unit(113,a,9), unseen=unit(114,fog,9,true);
merc.Mercenary=true;unseen.Mercenary=true;
city.Trail=2;noble.Trail=1;militia.Trail=5;
world.EntityManager.Mercenaries=[{function isNull(){return false;},function get(){return merc;}},
    {function isNull(){return true;}},{function isNull(){return false;},function get(){return unseen;}}];
local roster=[city,noble,militia]; // merc not tracked by a faction
for(local i=21;i<68;++i) roster.push(unit(i,a,8));
manager.Factions=[{getUnits=function(){return roster;}}];
requireTrue(tx.publish(root,world) && rx.draw(root.Wire,world),"specialized capped observation");
requireTrue(tx.collect(world).len()==32 && rx.m.Markers.len()==31 &&
    rx.m.Markers[110].getObservationFamily()==4 && rx.m.Markers[111].getObservationFamily()==5 &&
    rx.m.Markers[112].getObservationFamily()==6 && rx.m.Markers[113].getObservationFamily()==7 &&
    !(114 in rx.m.Markers),"newer faction and independent parties survive cap; guest fog stays intact");
world.EntityManager.Mercenaries=[];
requireTrue(tx.publish(root,world) && rx.draw(root.Wire,world) && !(110 in rx.m.Markers),
    "retire disappeared independent company");
print("BB_COOP_WANDERING_NPC_CODEC_PASS\n");

