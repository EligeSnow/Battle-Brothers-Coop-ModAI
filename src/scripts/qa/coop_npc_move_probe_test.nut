dofile("qa/coop_npc_move_probe.nut");
local probe = coop_npc_move_probe;
local unit = {
    m = { IsPlayer = false }, X = 1, Y = 2, Count = 0,
    function isAlive() { return true; },
    function getFaction() { return 24; },
    function getTroops() { return [1, 2]; },
    function getTile() { return { Coords = { X = this.X, Y = this.Y } }; },
    function setDestination(_v) { assert(_v == null); },
    function setPath(_v) { assert(_v == null); },
    function setPos(_v) { this.X = _v.X; this.Y = _v.Y; this.Count++; }
};
probe.World <- {
    function isValidTile(_x, _y) { return _x >= 0 && _x < 100 && _y >= 0 && _y < 100; },
    function getEntityByID(_id) { return _id == 7 ? unit : null; },
    function getTile(_x, _y) { return { Pos = { X = _x, Y = _y } }; }
};
local start = { ID = 7, Faction = 24, X = 1, Y = 2, Troops = 2 };
local host = { ID = 7, Faction = 24, X = 8, Y = 9, Troops = 2 };
local empty = { Create = [], Move = [], Death = [], Conflict = [] };
local manifest = { function captureLocal() { return [start]; } };
assert(probe.bootstrap(manifest, empty));
assert(!probe.bootstrap(manifest, empty));
local plan = { Create = [], Move = [{ Host = host, Local = start }],
               Death = [], Conflict = [] };
local applied = probe.applyVerifiedMoves(plan);
assert(applied.Moved == 1 && applied.Skipped == 0);
assert(unit.X == 8 && unit.Y == 9 && unit.Count == 1);
local stale = probe.applyVerifiedMoves(plan);
assert(stale.Moved == 0 && stale.Skipped == 1 && unit.Count == 1);
unit.m.IsPlayer = true;
local localNow = { ID = 7, Faction = 24, X = 8, Y = 9, Troops = 2 };
local next = { ID = 7, Faction = 24, X = 9, Y = 9, Troops = 2 };
assert(probe.applyVerifiedMoves({ Create = [], Move = [{ Host = next, Local = localNow }],
    Death = [], Conflict = [] }).Skipped == 1);
assert(unit.Count == 1);
print("NPC baseline-only visual move gate passed\n");
