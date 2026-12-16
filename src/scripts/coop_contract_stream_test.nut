// Run with the extracted exact-build sq.exe. This never touches a game save.
dofile("coop_contract_stream.nut");
dofile("../../../vanilla-1.5.0.15/scripts/tools/tag_collection.nut");
dofile("../../../vanilla-1.5.0.15/scripts/contracts/contract.nut");
local stream = this.coop_contract_stream;
local flags = clone this.tag_collection;
flags.m = {};
flags.set("Distance", 42);
flags.set("Scale", 1.25);
flags.set("Complete", false);
flags.set("Title", "a;b,\n");
local source = {
    ClassNameHash = 321,
    id = 15,
    name = "A; B, caravan",
    faction = 3,
    type = "contract.escort_caravan",
    deadline = 123.45678,
    flags = flags,
    getID = function() { return this.id; },
    getFaction = function() { return this.faction; },
    getType = function() { return this.type; },
    onSerialize = function( _out ) {
        _out.writeI32(this.id);
        _out.writeString(this.name);
        _out.writeU8(this.faction);
        _out.writeF32(this.deadline);
        this.flags.onSerialize(_out);
    }
};
local captured = stream.captureOffer(source);
if (captured == null) print("capture error: " + stream.LastCaptureError + "\n");
assert(captured != null && captured.Items.len() >= 5);
local wire = stream.encodeOffer(captured);
assert(wire != null && wire.len() < 2048);
local decoded = stream.decodeOffer(wire);
assert(decoded != null && decoded.Hash == 321 && decoded.ID == 15);
assert(decoded.Type == "contract.escort_caravan" && decoded.Faction == 3);
local targetFlags = clone this.tag_collection;
targetFlags.m = {};
local reader = stream.newReader(decoded);
assert(reader.readI32() == 15);
assert(reader.readString() == "A; B, caravan");
assert(reader.readU8() == 3);
assert(reader.readF32() == source.deadline);
targetFlags.onDeserialize(reader);
assert(reader.isAtEnd());
assert(targetFlags.get("Distance") == 42);
assert(targetFlags.get("Scale") == 1.25);
assert(targetFlags.get("Complete") == false);
assert(targetFlags.get("Title") == "a;b,\n");
assert(flags.get("Distance") == 42 && source.id == 15); // capture is read-only

assert(stream.decodeOffer(wire + ";8,1") == null);
assert(stream.decodeOffer(wire.slice(0, wire.len() - 1)) == null);
assert(stream.decodeOffer("CO1;hash=0321" + wire.slice(12)) == null);
local wrongType = stream.newReader(decoded);
local caught = false;
try { wrongType.readString(); } catch (e) { caught = true; }
assert(caught);

// Capture the exact vanilla base contract serializer without game side effects.
local baseContract = clone this.contract;
baseContract.m = clone this.contract.m;
baseContract.ClassNameHash <- 987;
baseContract.m.ID = 17;
baseContract.m.Name = "Base offer";
baseContract.m.Type = "contract.base";
baseContract.m.Faction = 3;
baseContract.m.TimeOut = 88.25;
baseContract.m.Flags = clone this.tag_collection;
baseContract.m.Flags.m = {};
baseContract.m.Flags.set("Origin", 3);
local baseCaptured = stream.captureOffer(baseContract);
assert(baseCaptured != null && baseCaptured.ID == 17);
local baseWire = stream.encodeOffer(baseCaptured);
assert(baseWire != null && baseWire.len() < 2048);
assert(stream.decodeOffer(baseWire) != null);
stream.World <- { Contracts = {
    getOpenContracts = function() { return [source, baseContract]; }
} };
local allOffers = stream.captureAllOpenOffers();
assert(allOffers != null && allOffers.Total == 2 && allOffers.Captured == 2);
assert(allOffers.Failures.len() == 0 && allOffers.Offers.len() == 2);
assert(allOffers.Bytes == wire.len() + baseWire.len());
assert(allOffers.MaxBytes >= baseWire.len());
local allWire = stream.encodeAll(allOffers, "20261208", "7");
assert(allWire != null && allWire.len() < 16000);
local allDecoded = stream.decodeAll(allWire, "20261208");
assert(allDecoded != null && allDecoded.Count == 2 &&
    allDecoded.Offers[0].ID == 15 && allDecoded.Offers[1].ID == 17);
assert(stream.acceptAll(allWire, "20261208") != null);
assert(stream.acceptAll(allWire, "20261208") != null);
assert(stream.decodeAll(allWire, "20261209") == null);
assert(stream.decodeAll(allWire + "x", "20261208") == null);
local firstLength = allWire.find(";len=");
local firstColon = allWire.find(":", firstLength + 5);
assert(firstLength != null && firstColon != null);
assert(stream.decodeAll(allWire.slice(0, firstLength + 5) + "1" +
    allWire.slice(firstColon), "20261208") == null);
local countPos = allWire.find(";count=");
assert(countPos != null);
assert(stream.decodeAll(allWire.slice(0, countPos + 7) + "3" +
    allWire.slice(countPos + 8), "20261208") == null);
local duplicate = { Total = 2, Captured = 2, Failures = [],
    Offers = [allOffers.Offers[0], allOffers.Offers[0]] };
assert(stream.encodeAll(duplicate, "20261208", "8") == null);
source.name = "Changed offer";
local changedWire = stream.encodeAll(stream.captureAllOpenOffers(), "20261208", "7");
assert(changedWire != null && changedWire != allWire);
assert(stream.acceptAll(changedWire, "20261208") == null);
source.name = "A; B, caravan";
local laterWire = stream.encodeAll(allOffers, "20261208", "8");
assert(stream.acceptAll(laterWire, "20261208") != null);
assert(stream.acceptAll(allWire, "20261208") == null);
print("typed contract stream and tag-collection roundtrip checks passed\n");
