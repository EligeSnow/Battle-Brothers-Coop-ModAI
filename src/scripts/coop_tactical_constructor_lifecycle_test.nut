// Exact script callback lifecycle on a detached Squirrel fixture only.
// It does not call native `new` or `Tactical.spawnEntity` in the game.
this.inherit <- function( _path, _child ) { return _child; };
this.createColor <- function( _color ) { return _color; };
this.createVec <- function( _x, _y ) { return { X = _x, Y = _y }; };
this.Math <- { rand = function( _a = 0, _b = 0 ) { return 0; } };
this.Const <- {
    BloodType = { None = 0, Red = 1 },
    MoraleState = { Steady = 0, Confident = 1 },
    MoraleCheckType = { Default = 0 }, FatalityType = { None = 0 },
    EntityType = { Player = 1 },
    DefaultMovementAPCost = 0, DefaultMovementFatigueCost = 0,
    Movement = { LevelDifferenceActionPointCost = 0,
        LevelDifferenceFatigueCost = 0 },
    Tactical = { MovementType = { Default = 0 } },
    ShakeCharacterLayers = [], Bodies = { AllMale = [0] },
    Sound = { DefaultOnDeathSound = "", ActorEvent = {
        NoDamageReceived = 0, DamageReceived = 1, Death = 2,
        Flee = 3, Fatigue = 4, COUNT = 5 } },
    HumanSounds = [{ NoDamageReceived = "n", DamageReceived = "d",
        Death = "x", Fatigue = "f" }]
};
local vanilla = "../../../vanilla-1.5.0.15/scripts/";
dofile(vanilla + "tools/tag_collection.nut");
dofile(vanilla + "entity/tactical/entity.nut");
dofile(vanilla + "entity/tactical/actor.nut");
dofile(vanilla + "entity/tactical/human.nut");
dofile(vanilla + "entity/tactical/player.nut");
local vanillaTag = this.tag_collection;
local vanillaEntity = this.entity;
local vanillaActor = this.actor;
local vanillaHuman = this.human;

local detached = {
    Const = this.Const, Math = this.Math,
    entity = null, actor = null, human = null,
    m = { Flags = null, Items = null, Skills = null, AIAgent = null,
        BaseProperties = null, CurrentProperties = null,
        Type = 0, Name = "", BloodType = 0, IsControlledByPlayer = false,
        IsGeneratingKillName = true, Bodies = [0], Body = 0,
        VoiceSet = 0, Sound = [], SoundVolume = [], SoundPitch = 1.0 },
    getFlags = this.entity.getFlags,
    create = this.player.create,
    new = function( _path ) {
        if (_path == "scripts/tools/tag_collection")
            return { m = {}, add = vanillaTag.add, set = vanillaTag.set,
                has = vanillaTag.has, onDeserialize = vanillaTag.onDeserialize };
        if (_path == "scripts/items/item_container" ||
            _path == "scripts/skills/skill_container")
            return { Actor = null,
                setActor = function( _actor ) { this.Actor = _actor; } };
        if (_path == "scripts/ai/tactical/player_agent")
            return { Actor = null,
                setActor = function( _actor ) { this.Actor = _actor; } };
        throw "unexpected constructor";
    }
};
detached.entity = { create = function() {
    vanillaEntity.create.call(detached);
}, onDeserialize = function( _in ) {
    vanillaEntity.onDeserialize.call(detached, _in);
} };
detached.actor = { create = function() {
    vanillaActor.create.call(detached);
}, onDeserialize = function( _in ) {
    vanillaActor.onDeserialize.call(detached, _in);
} };
detached.human = { create = function() {
    vanillaHuman.create.call(detached);
}, onDeserialize = function( _in ) {
    vanillaHuman.onDeserialize.call(detached, _in);
} };
detached.create();
assert(detached.m.Flags != null && detached.m.Items != null &&
    detached.m.Skills != null && detached.m.AIAgent != null);
assert(detached.m.Items.Actor == detached &&
    detached.m.Skills.Actor == detached && detached.m.AIAgent.Actor == detached);
assert(detached.m.BaseProperties == null &&
    detached.m.CurrentProperties == null); // Populated only by native onInit path.

// A failed vanilla actor read can leave earlier fields changed. The fixture
// intentionally demonstrates this on a detached object, never a live roster.
local reads = 0;
local input = {
    readU16 = function() { reads++; return 1; },
    readString = function() { reads++; return "probe"; },
    readU8 = function() { reads++; return 0; },
    readI32 = function() { reads++; return 7; }
};
local failed = false;
try { detached.actor.onDeserialize(input); }
catch (e) { failed = true; }
assert(failed && reads == 4 && detached.m.Flags.has("probe"));
assert(detached.m.BaseProperties == null && detached.m.Items.Actor == detached);
print("constructor lifecycle CLI passed; partial_read_mutation=true\n");
