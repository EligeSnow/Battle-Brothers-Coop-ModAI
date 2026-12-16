// Test of the exact 1.5.0.15 script APIs on bundled Squirrel 3.0.7 CLI.
// The game embeds Squirrel 3.0.4; no live game or original installation.
dofile("coop_tactical_roster_manifest.nut");
local model = this.coop_tactical_roster_manifest;
assert(!model.configure("guest", "20261206"));
assert(model.configure("party_B", "20261206"));
assert(!model.configure("party_A", "20261206"));

local makeSkill = function( _hash, _saved ) {
    return {
        ClassNameHash = _hash,
        saved = _saved,
        isSerialized = function() { return this.saved; }
    };
};
local makeBrother = function( _id, _name ) {
    return {
        id = _id, name = _name, hp = 72,
        items = [{ ClassNameHash = -123456, slot = 2,
            getCurrentSlotType = function() { return this.slot; } }],
        skills = [makeSkill(-2147483647 - 1, true),
            makeSkill(42, false), makeSkill(2147483647, true)],
        getID = function() { return this.id; },
        getName = function() { return this.name; },
        getLevel = function() { return 11; },
        getPlaceInFormation = function() { return 255; },
        getHitpoints = function() { return this.hp; },
        getHitpointsMax = function() { return 90; },
        getActionPoints = function() { return 7; },
        getActionPointsMax = function() { return 9; },
        getFatigue = function() { return 23; },
        getFatigueMax = function() { return 108; },
        getMoraleState = function() { return 4; },
        getItems = function() {
            return { all = this.items,
                getAllItems = function() { return this.all; } };
        },
        getSkills = function() { return { m = { Skills = this.skills } }; }
    };
};
local first = makeBrother(901, "����");
local second = makeBrother(-2147483647 - 1, "Arne");
local roster = {
    all = [first, second],
    getAll = function() { return this.all; }
};
local encoded = model.encodeLocal("1", roster);
assert(encoded != null && encoded.len() <= 16384);
assert(first.hp == 72 && first.skills.len() == 3 && first.items.len() == 1);
local decoded = model.parseReport(encoded, "party_B", "20261206");
assert(decoded != null && decoded.brothers.len() == 2);
assert(decoded.brothers[0].name == "����");
assert(decoded.brothers[0].formation == 255);
assert(decoded.brothers[0].items[0].slot == 2);
assert(decoded.brothers[0].items[0].classHash == -123456);
assert(decoded.brothers[0].skills.len() == 2);
assert(decoded.brothers[0].skills[0] == -2147483647 - 1);
assert(decoded.brothers[0].skills[1] == 2147483647);
assert(model.encodeReport(decoded, decoded.revision) == encoded);
assert(model.hexName("Bad\nName") == null);
assert(model.unhexName("0A") == null);
assert(model.parseReport("RM1|party_B|20261206|1|0\n",
    "party_B", "20261206") != null);
assert(model.parseReport("RM1|party_B|020261206|1|0\n",
    "party_B", "20261206") == null);

local receiver = clone model;
receiver.m = clone model.m;
receiver.m.LocalId = null;
receiver.m.RemoteId = null;
receiver.m.Seed = null;
assert(receiver.configure("party_A", "20261206"));
assert(receiver.acceptRemote(encoded));
assert(receiver.acceptRemote(encoded));
assert(receiver.getRemoteRoster().brothers[1].id == -2147483647 - 1);
assert(!receiver.parseReport(encoded, "party_A", "20261206"));
assert(!receiver.parseReport(encoded, "party_B", "20261207"));
assert(!receiver.acceptRemote(encoded.slice(0, encoded.len() - 1)));
assert(!receiver.acceptRemote(encoded + "\n"));

first.hp = 71;
local altered = model.encodeLocal("1", roster);
assert(altered != encoded && !receiver.acceptRemote(altered));
local advanced = model.encodeLocal("2", roster);
assert(receiver.acceptRemote(advanced));
assert(!receiver.acceptRemote(encoded));
assert(receiver.getRemoteRoster().brothers[0].hp == 71);

local lines = model.splitChar(encoded, 10);
local duplicate = "RM1|party_B|20261206|3|3\n" + lines[1] + "\n" +
    lines[1] + "\n" + lines[2] + "\n";
assert(model.parseReport(duplicate, "party_B", "20261206") == null);
assert(model.parseReport(encoded.slice(0, encoded.len() - 1) + "X\n",
    "party_B", "20261206") == null);
local tooLarge = "";
for (local i = 0; i <= 16384; i = ++i) tooLarge += "X";
assert(model.parseReport(tooLarge, "party_B", "20261206") == null);

local many = [];
for (local i = 0; i < 64; i = ++i)
{
    local brother = makeBrother(1000 + i, "LongBrotherName");
    brother.skills = [];
    for (local j = 0; j < 128; j = ++j)
        brother.skills.push(makeSkill(2147483647, true));
    many.push(brother);
}
roster.all = many;
assert(model.captureLocal(roster).brothers.len() == 64);
assert(model.encodeLocal("3", roster) == null); // Explicit size failure, no truncation.
roster.all.push(makeBrother(2000, "Overflow"));
assert(model.captureLocal(roster) == null);
print("roster manifest Squirrel CLI tests passed\n");
