// Pure authenticated-envelope/state-machine tests. No game or transport calls.
dofile("coop_npc_payload.nut");
dofile("coop_npc_entity_stream.nut");
local model = this.coop_npc_payload;
local stream = this.coop_npc_entity_stream;
local seed = "20261206";
local repeatText = function( _count ) {
    local result = "";
    for (local i = 0; i < _count; i = ++i) result += "X";
    return result;
};
local makeWire = function( _id, _revision, _text, _extra = null ) {
    local writer = model.newWriter();
    writer.writeString(_text);
    writer.writeI32(-1794546521);
    if (_extra != null) writer.writeString(_extra);
    local state = { ID = _id, Faction = 24, PosX = 1.5, PosY = 2.5,
        TileX = 10, TileY = 11, Fields = writer.Fields };
    local wire = model.encode(state, _revision, seed);
    assert(wire != null && model.decode(wire, seed) != null);
    return wire;
};
local makeWires = function( _count, _revision, _body ) {
    local wires = [];
    for (local i = 0; i < _count; i = ++i)
        wires.push(makeWire(18581 + i, _revision, _body));
    return wires;
};
assert(!stream.configure(null, seed));
assert(stream.configure(model, seed));
assert(stream.configure(model, seed));
assert(!stream.configure(model, "20261207"));
assert(stream.Seed == seed);

local four = stream.encodeRevision(makeWires(4, "1", "NPC"), "1");
assert(four != null && four.Messages.len() == 5 && four.Count == 4);
for (local i = 0; i < 4; i = ++i)
{
    assert(stream.accept(four.Messages[i]) == null && stream.LastError == null);
    assert(stream.Latest == null);
}
local complete = stream.accept(four.Messages[4]);
assert(complete != null && complete.Revision == "1" && complete.Count == 4);
assert(stream.Latest == complete && stream.Pending == null);
assert(complete.States[0].ID == 18581 && complete.States[3].ID == 18584);
assert(stream.accept(four.Messages[0]) == null && stream.LastError != null);
assert(stream.Latest == complete);

local many = stream.encodeRevision(makeWires(40, "2", repeatText(400)), "2");
assert(many != null && many.TotalBytes > 16384 && many.Messages.len() == 41);
foreach (message in many.Messages)
    assert(message.len() <= 16384);
for (local i = 0; i < 40; i = ++i)
{
    assert(stream.accept(many.Messages[i]) == null && stream.LastError == null);
    assert(stream.Latest == complete);
}
local second = stream.accept(many.Messages[40]);
assert(second != null && second.Count == 40 && second.Revision == "2");
assert(stream.Latest == second);

local three = stream.encodeRevision(makeWires(3, "3", "next"), "3");
assert(stream.accept(three.Messages[0]) == null && stream.LastError == null);
assert(stream.accept(three.Messages[2]) == null);
assert(stream.LastError == "accept:out-of-order-or-duplicate");
assert(stream.Latest == second && stream.Pending == null);
assert(stream.accept(three.Messages[0]) == null && stream.LastError == null);
assert(stream.accept(three.Messages[3]) == null);
assert(stream.LastError == "accept:incomplete-revision");
assert(stream.Latest == second);
for (local i = 0; i < 3; i = ++i)
    assert(stream.accept(three.Messages[i]) == null && stream.LastError == null);
assert(stream.accept(three.Messages[3]).Revision == "3");

local fourRev = stream.encodeRevision(makeWires(2, "4", "four"), "4");
local wrongSeed = fourRev.Messages[0];
local at = wrongSeed.find("seed=20261206");
assert(at != null);
wrongSeed = wrongSeed.slice(0, at) + "seed=20261207" +
    wrongSeed.slice(at + "seed=20261206".len());
assert(stream.accept(wrongSeed) == null && stream.LastError != null);
assert(stream.accept(fourRev.Messages[0]) == null && stream.LastError == null);
local badBarrier = "NPSB1;rev=4;seed=20261206;count=2;ids=18581,18583";
assert(stream.accept(badBarrier) == null);
assert(stream.LastError == "accept:incomplete-revision" ||
       stream.LastError == "accept:barrier-id-mismatch");
assert(stream.LastRevision == "3");

assert(stream.encodeRevision([makeWire(18582, "5", "a"),
    makeWire(18581, "5", "b")], "5") == null);
assert(stream.LastError.find("duplicate-or-unsorted") != null);
assert(stream.encodeRevision([makeWire(18581, "5", "a"),
    makeWire(18581, "5", "b")], "5") == null);
assert(stream.encodeRevision([makeWire(18581, "6", "wrong")], "5") == null);

local oversized = makeWire(19001, "5", repeatText(4096), repeatText(4096));
assert(stream.encodeRevision([oversized], "5") == null);
assert(stream.LastError.find("message-over-16k") != null);
local empty = stream.encodeRevision([], "5");
assert(empty != null && empty.Messages.len() == 1);
assert(stream.accept(empty.Messages[0]).Count == 0);
local known = stream.Latest;
local later = stream.encodeRevision(makeWires(2, "6", "after"), "6");
assert(stream.accept(later.Messages[0]) == null && stream.Pending != null);
local control = stream.encodeRetire("7", 18581, "gone");
assert(stream.accept(control) == null && stream.Pending != null);
assert(stream.accept(later.Messages[1]) == null);
assert(stream.accept(later.Messages[2]).Revision == "6");
known = stream.Latest;
local wrong = "NPSB1;rev=7;seed=20261207;retire=18581;kind=gone";
assert(stream.accept(wrong) == null && stream.Latest == known);
assert(stream.encodeRetire("7", 18581, "invented") == null);
local retired = stream.accept(control);
assert(retired.RetireID == 18581 && retired.RetireKind == "gone");
assert(stream.Latest == known && stream.LastRevision == "7");
assert(stream.accept(control) == null && stream.Latest == known);
local fixture = stream.accept(stream.encodeRetire("8", 18581, "qa-visual"));
assert(fixture.RetireKind == "qa-visual" && stream.Latest == known);
print("NPC atomic revision and retirement control checks passed\n");
