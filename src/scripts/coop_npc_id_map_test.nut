// Pure mapping test for the exact bundled sq.exe; do not mount in game.
dofile("coop_npc_id_map.nut");
local model = this.coop_npc_id_map;
assert(!model.configure("bad"));
assert(model.configure("20261206"));

local host = [
    { ID = 18830, Signature = "f=3;name=Brigands;troops=raider:2" },
    { ID = 18831, Signature = "f=6;name=Scouts;troops=scout:1" }
];
local guest = [
    { ID = 18830, Signature = "f=3;name=Brigands;troops=raider:2" },
    { ID = 18831, Signature = "f=6;name=Scouts;troops=scout:1" }
];
assert(model.bootstrap("1", host, guest));
assert(model.resolve(18830, host[0].Signature) == 18830);
assert(model.resolve(18830, "f=3;name=Different") == null);
assert(!model.bootstrap("2", host, guest));

// Host ID 18843 collides numerically with a separately generated guest NPC.
// Different identity must not be silently treated as a matching entity.
assert(!model.bindSpawn("2", 18843, 18843,
    "f=6;name=Orc Warband;troops=orc:7",
    "f=15;name=Caravan;troops=guard:10"));
assert(model.resolve(18843, "f=6;name=Orc Warband;troops=orc:7") == null);

// A guest entity created expressly for the host spawn may have a different
// engine ID; the mapping records it without changing either engine ID.
assert(model.bindSpawn("2", 18843, 18844,
    "f=6;name=Orc Warband;troops=orc:7",
    "f=6;name=Orc Warband;troops=orc:7"));
assert(model.resolve(18843, "f=6;name=Orc Warband;troops=orc:7") == 18844);
assert(!model.bindSpawn("2", 18843, 18845, "same", "same")); // replay
assert(!model.bindSpawn("3", 18850, 18844, "other", "other")); // guest ID bound
assert(!model.retire("3", 18843, 18843)); // wrong guest ID
assert(model.retire("3", 18843, 18844));
assert(model.resolve(18843, "f=6;name=Orc Warband;troops=orc:7") == null);
assert(!model.bindSpawn("4", 18843, 18846, "same", "same")); // tombstone

dofile("coop_npc_id_map.nut");
local fresh = this.coop_npc_id_map;
assert(fresh.configure("20261206"));
local wrongGuest = [
    { ID = 18830, Signature = host[0].Signature },
    { ID = 18831, Signature = "f=6;name=Other;troops=scout:1" }
];
assert(!fresh.bootstrap("1", host, wrongGuest));
assert(!fresh.m.Bootstrapped && fresh.resolve(18830, host[0].Signature) == null);
assert(fresh.bootstrap("1", host, guest));
assert(fresh.resolve(18831, host[1].Signature) == 18831);

dofile("coop_npc_id_map.nut");
local duplicates = this.coop_npc_id_map;
assert(duplicates.configure("20261206"));
local duplicateHost = [{ ID = 10, Signature = "same" },
                       { ID = 11, Signature = "same" }];
local duplicateGuest = [{ ID = 10, Signature = "same" },
                        { ID = 11, Signature = "same" }];
assert(duplicates.bootstrap("1", duplicateHost, duplicateGuest));
assert(duplicates.resolve(10, "same") == 10 &&
       duplicates.resolve(11, "same") == 11);

dofile("coop_npc_id_map.nut");
local ambiguous = this.coop_npc_id_map;
assert(ambiguous.configure("20261206"));
assert(!ambiguous.bootstrap("1", duplicateHost,
    [{ ID = 20, Signature = "same" }, { ID = 21, Signature = "same" }]));
assert(!ambiguous.m.Bootstrapped);
print("NPC host/guest ID mapping, collision and tombstone checks passed\n");
