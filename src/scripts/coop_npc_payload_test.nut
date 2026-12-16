// Pure typed-writer roundtrip under the exact bundled sq.exe. No game save or
// onDeserialize is invoked; this file is never mounted into a game client.
dofile("coop_npc_payload.nut");
local model = this.coop_npc_payload;
local substitute = function( _text, _old, _new ) {
    local at = _text.find(_old);
    assert(at != null);
    return _text.slice(0, at) + _new + _text.slice(at + _old.len());
};
local npc = {
    m = { IsPlayer = false, Name = "Raiders", Inventory = [], Controller = null },
    isAlive = function() { return true; },
    getID = function() { return 18843; },
    getFaction = function() { return 6; },
    getPos = function() { return { X = 123.125, Y = -4.25 }; },
    getTile = function() { return { Coords = { X = 98, Y = 40 } }; },
    getTroops = function() { return [1, 2, 3]; },
    onSerialize = function( _out ) {
        _out.writeString(this.m.Name);
        _out.writeString("semi;colon:pipe|and utf8");
        _out.writeU8(3);
        _out.writeI8(-4);
        _out.writeU16(65535);
        _out.writeI16(-32768);
        _out.writeU32(-1); // Squirrel representation of 0xffffffff.
        _out.writeI32(-1794546521);
        _out.writeI32("-2147483648".tointeger());
        _out.writeF32(1.234567);
        _out.writeBool(true);
        _out.writeBool(false);
    }
};
local state = model.capture(npc);
assert(state != null && state.ID == 18843 && state.Faction == 6);
assert(state.Fields.len() == 12 && state.Fields[0].Value == "Raiders");
local wire = model.encode(state, "42", "20261206");
assert(wire != null && wire.slice(0, 5) == "NPS1;");
local parsed = model.decode(wire, "20261206");
assert(parsed != null && parsed.ID == state.ID && parsed.TileX == state.TileX);
assert(parsed.Fields.len() == state.Fields.len());
for (local i = 0; i < state.Fields.len(); i = ++i)
{
    assert(parsed.Fields[i].Type == state.Fields[i].Type);
    assert(parsed.Fields[i].Value == state.Fields[i].Value);
}
assert(model.encode(parsed, parsed.Sequence, parsed.Seed) == wire);
assert(wire.find("6:-1794546521") != null);
assert(npc.m.Name == "Raiders");

assert(model.parseInteger("-2147483647", -2147483647, 2147483647) == -2147483647);
assert(model.parseInteger("2147483647", -2147483647, 2147483647) == 2147483647);
assert(model.parseInteger("-2147483648", -2147483647, 2147483647) == null);
assert(model.parseInteger("-2147483649", -2147483647, 2147483647) == null);
assert(model.parseInteger("2147483648", -2147483647, 2147483647) == null);
assert(model.parseInteger("-01794546521", -2147483647, 2147483647) == null);
assert(model.parseInteger("-12345678901", -2147483647, 2147483647) == null);

assert(model.decode(wire, "20261207") == null);
assert(model.LastError == "decode:invalid-header");
assert(model.decode(wire + ";", "20261206") == null);
assert(model.decode(substitute(wire, ";n=12;", ";n=13;"), "20261206") == null);
local badHex = substitute(wire, "9:52616964657273", "9:5261696465727Z");
assert(model.decode(badHex, "20261206") == null);
local badBool = substitute(wire, "8:1", "8:2");
assert(model.decode(badBool, "20261206") == null);
local badFloat = substitute(wire, "7:1.23456705", "7:1.23456705x");
assert(model.decode(badFloat, "20261206") == null);
local badI32 = substitute(wire, "6:-1794546521", "6:-2147483649");
assert(model.decode(badI32, "20261206") == null);
assert(model.LastError != null);
assert(model.decode(wire, "20261206") != null && model.LastError == null);

assert(model.capture(null) == null && model.LastError == "capture:entity-null");
local originalSerialize = npc.onSerialize;
npc.onSerialize = function( _out ) { _out.writeU16(1.0); };
local wholeFloat = model.capture(npc);
assert(wholeFloat != null && wholeFloat.Fields[0].Type == 3 &&
    wholeFloat.Fields[0].Value == 1);
npc.onSerialize = function( _out ) { _out.writeU16(1.5); };
assert(model.capture(npc) == null);
assert(model.LastError.find("NPC_PAYLOAD_BAD_INTEGER:type=3:kind=float") != null);
npc.onSerialize = originalSerialize;
assert(model.capture(npc) != null && model.LastError == null);

print("NPC typed callback payload strict roundtrip checks passed\n");
