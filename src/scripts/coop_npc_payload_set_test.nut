// Pure bounded NPSSET1 tests under the bundled sq.exe. No game calls.
dofile("coop_npc_payload.nut");
dofile("coop_npc_payload_set.nut");
local model = this.coop_npc_payload;
local setModel = this.coop_npc_payload_set;
local seed = "20261206";
local revision = "7";
assert(setModel.encode([], revision, seed) == null);
assert(setModel.LastError == "encode:missing-payload");
assert(setModel.decode("", seed) == null);
assert(setModel.LastError == "decode:missing-payload");
assert(!setModel.configure(null));
assert(setModel.LastError == "configure:invalid-payload");
assert(!setModel.configure({}));
assert(setModel.configure(model));
assert(setModel.configure(model));
local differentPayload = {
    validU64 = model.validU64, parseInteger = model.parseInteger,
    encode = model.encode, decode = model.decode
};
assert(!setModel.configure(differentPayload));
assert(setModel.LastError == "configure:already-configured");
// Mimic this.new(): retain only the injected instance, not a root binding.
this.coop_npc_payload = null;

local repeatText = function( _count ) {
    local result = "";
    for (local i = 0; i < _count; i = ++i) result += "X";
    return result;
};
local makeWire = function( _id, _text, _faction = 24 ) {
    local npc = {
        m = { IsPlayer = false, Inventory = [], Controller = null },
        isAlive = function() { return true; },
        getID = function() { return _id; },
        getFaction = function() { return _faction; },
        getTroops = function() { return [1, 2, 3]; },
        getPos = function() { return { X = 100.5, Y = -20.25 }; },
        getTile = function() { return { Coords = { X = 71, Y = -18 } }; },
        onSerialize = function( _out ) {
            _out.writeString(_text);
            _out.writeI32(-1794546521);
            _out.writeBool(true);
        }
    };
    local state = model.capture(npc);
    assert(state != null);
    local wire = model.encode(state, revision, seed);
    assert(wire != null && model.decode(wire, seed) != null);
    return wire;
};

local wires8 = [];
for (local i = 0; i < 8; i = ++i)
    wires8.push(makeWire(18581 + i, "NPC " + i));
local wires4 = wires8.slice(0, 4);
foreach (wires in [wires4, wires8])
{
    local text = setModel.encode(wires, revision, seed);
    assert(text != null && text.len() <= 16384);
    local decoded = setModel.decode(text, seed);
    assert(decoded != null && decoded.Records.len() == wires.len());
    assert(decoded.Revision == revision && decoded.Seed == seed);
    for (local i = 0; i < wires.len(); i = ++i)
    {
        assert(decoded.Records[i].Wire == wires[i]);
        assert(decoded.Records[i].ID == 18581 + i);
    }
    assert(setModel.encode(wires, decoded.Revision, decoded.Seed) == text);
    assert(setModel.decode(text + "x", seed) == null);
    assert(setModel.decode(text, "20261207") == null);
}

assert(setModel.encode([wires4[1], wires4[0]], revision, seed) == null);
assert(setModel.LastError.find("duplicate-or-unsorted-id") != null);
assert(setModel.encode([wires4[0], wires4[0]], revision, seed) == null);
assert(setModel.encode(wires4, "8", seed) == null);

local text4 = setModel.encode(wires4, revision, seed);
local header = "NPSSET1;rev=7;seed=20261206;count=4;";
assert(text4.slice(0, header.len()) == header);
local first = "18581," + wires4[0].len() + ":";
assert(text4.slice(header.len(), header.len() + first.len()) == first);
local tail = text4.slice(header.len() + first.len());
assert(setModel.decode(header + "18581,0:" + tail, seed) == null);
assert(setModel.decode(header + "18581,99999:" + tail, seed) == null);
assert(setModel.decode(header + "18581,0" + wires4[0].len() + ":" + tail, seed) == null);
assert(setModel.decode(header + "18580," + wires4[0].len() + ":" + tail, seed) == null);
assert(setModel.decode("NPSSET1;rev=07;seed=20261206;count=4;" +
    text4.slice(header.len()), seed) == null);
assert(setModel.decode("NPSSET1;rev=7;seed=20261206;count=04;" +
    text4.slice(header.len()), seed) == null);
assert(setModel.decode("NPSSET1;rev=7;seed=20261206;count=5;" +
    text4.slice(header.len()), seed) == null);

local huge = repeatText(4096);
local hugeWires = [];
for (local i = 0; i < 8; i = ++i)
    hugeWires.push(makeWire(20001 + i, huge));
assert(setModel.encode(hugeWires, revision, seed) == null);
assert(setModel.LastError == "encode:too-large");

local fixed = makeWire(21001, huge);
local empty = makeWire(21002, "");
local baseSet = setModel.encode([fixed, empty], revision, seed);
assert(baseSet != null && baseSet.len() < 16384);
local estimate = (16384 - baseSet.len()) / 2;
local atLimit = null;
for (local faction = 2; faction <= 24 && atLimit == null; faction += 22)
{
    for (local delta = -4; delta <= 4 && atLimit == null; delta = ++delta)
    {
        local size = estimate + delta;
        if (size < 0 || size > 4096) continue;
        local candidate = setModel.encode([fixed, makeWire(21002,
            repeatText(size), faction)], revision, seed);
        if (candidate != null && candidate.len() == 16384) atLimit = candidate;
    }
}
assert(atLimit != null && setModel.decode(atLimit, seed) != null);
assert(setModel.decode(atLimit + "X", seed) == null);
assert(setModel.LastError == "decode:invalid-input");

local emptySet = setModel.encode([], revision, seed);
assert(emptySet != null && setModel.decode(emptySet, seed).Records.len() == 0);
print("NPSSET1 4/8 NPC bounded roundtrip and fail-closed checks passed\n");
