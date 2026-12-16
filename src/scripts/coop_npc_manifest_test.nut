// Run with the bundled exact-build sq.exe; do not mount in game.
dofile("coop_npc_manifest.nut");
local model = this.coop_npc_manifest;
assert(!model.configure("bad"));
assert(model.configure("20261206"));

local makeUnit = function( _id, _x, _y, _troops = 2 ) {
    return {
        id = _id, x = _x, y = _y, troops = _troops,
        getID = function() { return this.id; },
        getTile = function() { return { Coords = { X = this.x, Y = this.y } }; },
        getTroops = function() { local result = []; for (local i = 0; i < this.troops; i = ++i) result.push(i); return result; },
        isAlive = function() { return true; }
    };
};
local unitA = makeUnit(101, 2, 4);
local unitB = makeUnit(102, 3, 5);
local faction = {
    units = [unitA, unitB],
    getID = function() { return 3; },
    getUnits = function() { return this.units; }
};
local world = {
    FactionManager = { getFactions = function() { return [null, faction]; } },
    isValidTile = function( _x, _y ) { return _x >= -100 && _x <= 100 && _y >= -100 && _y <= 100; }
};
model.World <- world;
local baseline = model.encodeLocal("1");
assert(baseline == "N1;seq=1;seed=20261206;count=2;101,3,2,4,2;102,3,3,5,2");
local plan = model.acceptRemote(baseline);
assert(plan != null && plan.Create.len() == 0 && plan.Move.len() == 0 &&
    plan.Death.len() == 0 && plan.Conflict.len() == 0);
assert(model.acceptRemote(baseline) == plan);

// Host moved 101, created 103 and lost 102. The guest remains unchanged.
local hostA = makeUnit(101, 6, 4);
local hostC = makeUnit(103, 7, 5);
faction.units = [hostC, hostA];
local changed = model.encodeLocal("2");
faction.units = [unitA, unitB];
plan = model.acceptRemote(changed);
assert(plan != null && plan.Create.len() == 1 && plan.Create[0].ID == 103);
assert(plan.Move.len() == 1 && plan.Move[0].Host.ID == 101 &&
    plan.Move[0].Host.X == 6);
assert(plan.Death.len() == 1 && plan.Death[0].ID == 102);
assert(plan.Conflict.len() == 0);
assert(unitA.x == 2 && unitB.isAlive()); // observer never mutates NPCs

assert(model.acceptRemote(baseline) == null); // stale sequence
assert(model.acceptRemote(changed + ";") == null); // same sequence, altered bytes
assert(model.acceptRemote("N1;seq=3;seed=20261207;count=0") == null);
assert(model.acceptRemote("N1;seq=3;seed=20261206;count=1;101,3,999,4,2") == null);
assert(model.acceptRemote("N1;seq=3;seed=20261206;count=2;101,3,2,4,2;101,3,3,5,2") == null);
assert(model.acceptRemote("N1;seq=3;seed=20261206;count=1;101,4,2,4,2") != null);
assert(model.m.LastPlan.Conflict.len() == 1); // wrong faction cannot be moved silently

print("NPC identity, move/create/death planning and fail-closed checks passed\n");
