// Detached exact-Squirrel identity witness test. No world mutation.
dofile("coop_static_identity_probe.nut");
local model = this.coop_static_identity_probe;
local entity = function( _id, _faction, _x, _y, _type, _name ) {
    return {
        ID = _id, Faction = _faction, X = _x, Y = _y,
        TypeID = _type, Name = _name,
        isAlive = function() { return true; },
        getID = function() { return this.ID; },
        getFaction = function() { return this.Faction; },
        getTile = function() { return { Coords = { X = this.X, Y = this.Y } }; },
        getTypeID = function() { return this.TypeID; },
        getName = function() { return this.Name; }
    };
};
local settlements = [entity(10, 3, 5, 6, "town", "Oak")];
local locations = [entity(20, 7, -2, 8, "camp", "Raiders")];
local records = model.capture(settlements, locations);
assert(records != null && records.len() == 2);
assert(records[0].ID == 10 && records[0].Kind == "S");
assert(records[0].Signature == "S,3,5,6,746F776E,4F616B");
assert(records[1].ID == 20 && records[1].Kind == "L");
assert(model.capture(settlements, [entity(10, 7, -2, 8, "camp", "Raiders")]) == null);
assert(model.LastError == "capture:duplicate-id-or-signature");
assert(model.capture(settlements,
    [entity(21, 3, 5, 6, "town", "Oak")]) != null);
assert(model.capture(settlements,
    [entity(21, 7, -2, 8, "camp", "Raiders"),
     entity(22, 7, -2, 8, "camp", "Raiders")]) == null);
assert(model.LastError == "capture:duplicate-id-or-signature");
local longName = "";
for (local i = 0; i < 129; i = ++i) longName += "x";
assert(model.capture([entity(11, 3, 5, 6, "town", longName)], []) == null);
local equal = model.match(records, records);
assert(equal != null && equal.Count == 2 &&
    equal.HostToGuest[10] == 10 && equal.HostToGuest[20] == 20);
local remapped = [
    { ID = 110, Signature = records[0].Signature },
    { ID = 120, Signature = records[1].Signature }
];
local map = model.match(records, remapped);
assert(map != null && map.HostToGuest[10] == 110 &&
    map.HostToGuest[20] == 120 && map.GuestToHost[110] == 10);
assert(model.match(records, [remapped[0], remapped[0]]) == null);
assert(model.match(records, [remapped[0],
    { ID = 120, Signature = "L,7,-2,8,63616D70,4F74686572" }]) == null);
print("static settlement/location identity witness checks passed\n");
