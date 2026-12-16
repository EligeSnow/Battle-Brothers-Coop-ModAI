// Run with the exact game's Squirrel 3.0.7 sq.exe; never mount in the game.
dofile("coop_world_digest.nut");
local model = this.coop_world_digest;

local makeEntity = function( _id, _x, _y, _type = "" ) {
    return {
        id = _id, x = _x, y = _y, type = _type,
        getID = function() { return this.id; },
        getTile = function() { return { Coords = { X = this.x, Y = this.y } }; },
        getTypeID = function() { return this.type; },
        getFaction = function() { return 3; },
        isAlive = function() { return true; }
    };
};
local unitA = makeEntity(101, 2, 4);
local unitB = makeEntity(102, 3, 5);
local faction = {
    id = 3, units = [unitA, unitB],
    getID = function() { return this.id; },
    getType = function() { return 8; },
    getUnits = function() { return this.units; }
};
local contract = {
    id = 10,
    m = { TimeOut = 99.5 },
    getID = function() { return this.id; },
    getType = function() { return "contract.delivery"; },
    getFaction = function() { return 3; },
    isValid = function() { return true; }
};
local world = {
    mtime = { Days = 1, IsDaytime = true },
    FactionManager = { factions = [null, faction], getFactions = function() { return this.factions; } },
    EntityManager = {
        settlements = [makeEntity(20, 7, 9)],
        locations = [makeEntity(30, 11, 12, "location.ruins")],
        getSettlements = function() { return this.settlements; },
        getLocations = function() { return this.locations; }
    },
    Contracts = { offers = [contract], getOpenContracts = function() { return this.offers; } },
    getTime = function() { return this.mtime; }
};
model.World <- world;
model.Time <- { getVirtualTimeF = function() { return 5.3; } };

local first = model.capture();
assert(first != null && first.Factions.Count == 1 && first.Units.Count == 2);
assert(first.Settlements.Count == 1 && first.Locations.Count == 1);
assert(first.Offers.Count == 1 && first.Deadlines.Count == 1);
local encoded = model.encode(first);
assert(encoded.slice(0, 4) == "WD1;" && encoded.find(";vt=5;") != null);

faction.units = [unitB, unitA];
assert(model.encode(model.capture()) == encoded); // entity order is immaterial
unitA.x = 6;
local moved = model.capture();
assert(moved.Units.A != first.Units.A || moved.Units.B != first.Units.B);
assert(moved.Offers.A == first.Offers.A && moved.Deadlines.A == first.Deadlines.A);
unitA.x = 2;

contract.m.TimeOut = 100.5;
local delayed = model.capture();
assert(delayed.Offers.A == first.Offers.A && delayed.Offers.B == first.Offers.B);
assert(delayed.Deadlines.A != first.Deadlines.A || delayed.Deadlines.B != first.Deadlines.B);
assert(contract.m.TimeOut == 100.5 && world.mtime.Days == 1);
print("read-only world/contract divergence digest checks passed\n");
