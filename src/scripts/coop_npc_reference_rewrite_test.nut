// Pure typed callback test. IDs are local mock values; no game world is used.
dofile("coop_npc_payload.nut");
dofile("coop_npc_reference_rewrite.nut");
local model = this.coop_npc_payload;
local rewrite = this.coop_npc_reference_rewrite;
local names = ["ambush", "attack_zone", "conquer", "convert", "despawn",
    "destroy", "guard", "intercept", "mercenary", "move", "occupy",
    "patrol", "raid", "roam", "sleep", "swim", "unload", "wait"];
local hashes = {};
for (local i = 0; i < names.len(); i = ++i)
    hashes["" + (100 + i)] <- names[i];
local ids = {};
for (local i = 1; i <= 8; i = ++i)
    ids["" + (3000 + i)] <- 4000 + i;

local makeState = function( _controller ) {
    local w = model.newWriter();
    w.writeString("Host NPC"); w.writeString("Description"); w.writeU8(1);
    w.writeU16(101); w.writeU8(2); w.writeF32(0.75);
    w.writeI8(0); w.writeString("Raider"); w.writeI32(12345);
    w.writeI32(0); w.writeI32(-1794546521);
    w.writeF32(100.0); w.writeF32(1.0); w.writeU8(1);
    w.writeString("misc.loot");
    w.writeF32(1.0);
    for (local i = 0; i < 6; i = ++i) w.writeBool(true);
    w.writeU16(4);
    w.writeString("I"); w.writeU8(0); w.writeI32(-17);
    w.writeString("F"); w.writeU8(1); w.writeF32(1.5);
    w.writeString("B"); w.writeU8(2); w.writeBool(true);
    w.writeString("S"); w.writeU8(3); w.writeString("tag-value");
    w.writeBool(false);
    for (local i = 0; i < 5; i = ++i) w.writeF32(0.0);
    w.writeU8(1); w.writeF32(0.0); w.writeU16(0);
    w.writeI32(_controller ? 1 : 0);
    if (_controller)
    {
        w.writeU16(1); w.writeU32(3001); w.writeF32(1.0);
        w.writeF32(2.0); w.writeI32(10);
        w.writeBool(true); w.writeBool(true); w.writeU32(3002);
        w.writeF32(0.0); w.writeBool(true); w.writeF32(0.0);
        w.writeU8(names.len());
        foreach (index, kind in names)
        {
            w.writeI32(100 + index);
            w.writeBool(true); // world_behavior.IsEnabled
            if (kind == "ambush") w.writeF32(0.0);
            else if (kind == "attack_zone" || kind == "swim")
            { w.writeI16(1); w.writeI16(2); }
            else if (kind == "conquer" || kind == "raid")
            {
                w.writeI16(1); w.writeI16(2);
                if (kind == "conquer") w.writeBool(false);
                w.writeF32(0.0); w.writeF32(0.0);
            }
            else if (kind == "convert" || kind == "destroy")
            {
                w.writeI16(1); w.writeI16(2);
                w.writeU32(kind == "convert" ? 3003 : 3004);
                w.writeBool(false); w.writeF32(0.0); w.writeF32(0.0);
            }
            else if (kind == "guard")
            { w.writeI16(1); w.writeI16(2); w.writeF32(0.0); w.writeF32(0.0); }
            else if (kind == "intercept" || kind == "mercenary")
                w.writeU32(kind == "intercept" ? 3005 : 3006);
            else if (kind == "move" || kind == "patrol")
            {
                w.writeI16(1); w.writeI16(2); w.writeBool(false); w.writeBool(false);
                if (kind == "patrol") w.writeF32(0.0);
            }
            else if (kind == "occupy")
            {
                w.writeU32(3007); w.writeBool(false);
                w.writeF32(0.0); w.writeF32(0.0);
            }
            else if (kind == "roam")
            {
                for (local i = 0; i < 19; i = ++i) w.writeBool(true);
                w.writeU32(3008); w.writeU8(1); w.writeU8(5);
                w.writeF32(0.0); w.writeF32(0.0); w.writeBool(false);
            }
            else if (kind == "sleep" || kind == "wait")
            { w.writeF32(0.0); w.writeF32(0.0); }
        }
    }
    for (local i = 0; i < 4; i = ++i) w.writeU16(0);
    for (local i = 0; i < 5; i = ++i) w.writeBool(false);
    w.writeF32(-900.0); w.writeU8(0);
    local state = { ID = 18581, Faction = 24, PosX = 100.5,
        PosY = -20.25, TileX = 71, TileY = -18, Fields = w.Fields };
    local wire = model.encode(state, "7", "20261206");
    assert(wire != null);
    return model.decode(wire, "20261206");
};

local state = makeState(true);
assert(state != null);
local translated = rewrite.rewrite(state, hashes, ids);
assert(translated != null && translated.References.len() == 8);
local inspected = rewrite.inspect(state, hashes);
assert(inspected != null && inspected.References.len() == 8);
foreach (ref in inspected.References)
    assert(ref.HostID >= 3001 && ref.HostID <= 3008 && !("GuestID" in ref));
assert(translated.HostID == state.ID);
foreach (ref in translated.References)
{
    assert(ref.GuestID == ref.HostID + 1000);
    assert(state.Fields[ref.Index].Value == ref.HostID);
    assert(translated.Fields[ref.Index].Value == ref.GuestID);
}
for (local i = 0; i < state.Fields.len(); i = ++i)
{
    if (state.Fields[i].Type != 5 || state.Fields[i].Value < 3001 ||
        state.Fields[i].Value > 3008)
        assert(translated.Fields[i].Value == state.Fields[i].Value);
}
local noController = rewrite.rewrite(makeState(false), hashes, ids);
assert(noController != null && noController.References.len() == 0);
local zeroReference = makeState(true);
foreach (field in zeroReference.Fields)
    if (field.Type == 5 && field.Value == 3001) { field.Value = 0; break; }
local zeroTranslated = rewrite.rewrite(zeroReference, hashes, ids);
assert(zeroTranslated != null && zeroTranslated.References.len() == 7);
local missing = {};
assert(rewrite.rewrite(state, hashes, missing) == null);
assert(rewrite.LastError.find("unmapped-host-id") != null);
local unknownHashes = {};
assert(rewrite.rewrite(state, unknownHashes, ids) == null);
assert(rewrite.LastError.find("unknown-order-hash") != null);
local malformed = makeState(false);
malformed.Fields.push({ Type = 1, Value = 0 });
assert(rewrite.rewrite(malformed, hashes, ids) == null);
assert(rewrite.LastError.find("trailing-fields") != null);
local badType = makeState(false);
badType.Fields[0].Type = 1;
assert(rewrite.rewrite(badType, hashes, ids) == null);
assert(rewrite.LastError.find("type-or-end") != null);
print("NPC controller and all 18 vanilla order reference rewrites passed\n");
