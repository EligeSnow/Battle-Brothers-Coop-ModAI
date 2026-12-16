// Isolated Squirrel CLI test of read-only native IO hash preflight.
dofile("coop_tactical_class_preflight.nut");
local model = this.coop_tactical_class_preflight;
local item = { ClassNameHash = -1234,
    getCurrentSlotType = function() { return 2; } };
local skill = { ClassNameHash = 5678, saved = true,
    isSerialized = function() { return this.saved; } };
local transient = { ClassNameHash = 9999, saved = false,
    isSerialized = function() { return this.saved; } };
local inventory = [item];
local abilities = [skill, transient];
local actor = {
    getItems = function() {
        return { items = inventory,
            getAllItems = function() { return this.items; } };
    },
    getSkills = function() { return { m = { Skills = abilities } }; }
};
local paths = {
    ["-1234"] = "scripts/items/weapons/test_sword",
    ["5678"] = "scripts/skills/perks/test_perk"
};
local hashes = {
    ["scripts/items/weapons/test_sword"] = -1234,
    ["scripts/skills/perks/test_perk"] = 5678
};
local io = {
    scriptFilenameByHash = function( _hash ) {
        return ("" + _hash) in paths ? paths["" + _hash] : null;
    },
    scriptHashByFilename = function( _path ) {
        return _path in hashes ? hashes[_path] : null;
    }
};
local result = model.captureActor(actor, io, "party_B:901");
assert(result != null && result.items == 1 && result.skills == 1);
assert(result.text == "CL1|party_B:901|1|1\n" +
    "I|2|-1234|scripts/items/weapons/test_sword\n" +
    "S|5678|scripts/skills/perks/test_perk\n");
assert(inventory.len() == 1 && abilities.len() == 2 &&
    item.ClassNameHash == -1234 && skill.saved);
assert(model.captureActor(actor, io, "bad|id") == null);
hashes["scripts/items/weapons/test_sword"] = 1234;
assert(model.captureActor(actor, io, "party_B:901") == null);
hashes["scripts/items/weapons/test_sword"] = -1234;
paths["-1234"] = "scripts/items/../evil";
assert(model.captureActor(actor, io, "party_B:901") == null);
paths["-1234"] = "scripts/items/weapons/test_sword";
inventory.clear();
for (local i = 0; i < 33; i = ++i) inventory.push(item);
assert(model.captureActor(actor, io, "party_B:901") == null);
print("class preflight CLI passed; bytes=" + result.bytes + "\n");
