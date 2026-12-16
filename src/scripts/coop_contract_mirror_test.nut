// Run with the extracted 1.5.0.15 sq.exe. No game state is loaded or changed.
dofile("coop_contract_stream.nut");
dofile("coop_contract_mirror.nut");
local stream = this.coop_contract_stream;
local mirror = this.coop_contract_mirror;

local first = { Hash = 101, ID = 11, Type = "contract.test_one",
    Faction = 2, Items = [{ Kind = "i", Value = 11 }] };
local second = { Hash = 102, ID = 19, Type = "contract.test_two",
    Faction = 3, Items = [{ Kind = "s", Value = "offer" }] };
local firstWire = stream.encodeOffer(first);
local secondWire = stream.encodeOffer(second);
assert(firstWire != null && secondWire != null);
local capture = { Total = 2, Captured = 2, Failures = [], Offers = [
    { ID = 19, Hash = 102, Type = second.Type, Bytes = secondWire.len(), Wire = secondWire },
    { ID = 11, Hash = 101, Type = first.Type, Bytes = firstWire.len(), Wire = firstWire }
] };
local initial = stream.encodeAll(capture, "1234", "1");
assert(initial != null && mirror.configure("1234", stream));
assert(mirror.getCount() == 0 && mirror.getRevision() == "0");
assert(mirror.acceptSet(initial));
assert(mirror.getCount() == 2 && mirror.getRevision() == "1");
assert(mirror.getKeys()[0] == "host:11" && mirror.getKeys()[1] == "host:19");
local offer = mirror.getOffer(19);
assert(offer != null && offer.HostID == 19 && offer.Key == "host:19");
assert(offer.Type == second.Type && offer.Faction == 3 && offer.Wire == secondWire);
offer.Type = "contract.changed";
local keys = mirror.getKeys();
keys.clear();
assert(mirror.getCount() == 2 && mirror.getOffer(19).Type == second.Type);
assert(mirror.getOffer(0) == null && mirror.getOffer(999) == null);

// Duplicate delivery is idempotent. Wrong seed, changed same revision and
// older revision must leave the complete published cache untouched.
assert(mirror.acceptSet(initial));
assert(!mirror.configure("4321", stream));
assert(!mirror.acceptSet(stream.encodeAll(capture, "4321", "2")));
local changed = { Total = 1, Captured = 1, Failures = [], Offers = [capture.Offers[0]] };
assert(!mirror.acceptSet(stream.encodeAll(changed, "1234", "1")));
assert(mirror.getCount() == 2 && mirror.getRevision() == "1");
assert(!mirror.acceptSet(initial + "x"));
assert(mirror.getCount() == 2);

// A newer complete set replaces the cache atomically. The old ID no longer
// resolves, while the host's ID is kept outside the vanilla contract namespace.
local newer = stream.encodeAll(changed, "1234", "2");
assert(newer != null && mirror.acceptSet(newer));
assert(mirror.getCount() == 1 && mirror.getRevision() == "2");
assert(mirror.getOffer(11) == null && mirror.getOffer(19).Key == "host:19");
assert(!mirror.acceptSet(initial));
assert(mirror.getCount() == 1 && mirror.getRevision() == "2");
print("read-only contract mirror checks passed\n");
