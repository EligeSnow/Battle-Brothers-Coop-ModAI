// Run with the exact game's Squirrel 3.0.7 sq.exe; this is not mounted in game.
dofile("coop_company_assets.nut");

local model = this.coop_company_assets;
assert(!model.configure("party_X", "20261206"));
assert(model.configure("party_A", "20261206"));
assert(model.configure("party_A", "20261206"));
assert(!model.configure("party_B", "20261206"));

local vanillaAssets = {
    money = 1250,
    getMoney = function() { return this.money; },
    getFood = function() { return 18.0; },
    getAmmo = function() { return 25; },
    getArmorParts = function() { return 12; },
    getMedicine = function() { return 9; }
};
local roster = { getSize = function() { return 3; } };
model.World <- {
    Assets = vanillaAssets,
    getPlayerRoster = function() { return roster; }
};

local own = model.captureLocal();
assert(own.id == "party_A" && own.money == 1250 && own.brothers == 3);
assert(model.encodeLocal() ==
    "A1;id=party_A;money=1250;food=18;ammo=25;parts=12;medicine=9;brothers=3");

local report = "AS1;seq=1;seed=20261206;id=party_B;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=4";
assert(model.acceptRemote(report));
assert(model.acceptRemote(report));
assert(model.getRemoteAssets().id == "party_B");
assert(model.getRemoteAssets().money == 900);
assert(model.getRemoteAssets().brothers == 4);
assert(vanillaAssets.money == 1250);

assert(!model.acceptRemote("AS1;seq=1;seed=20261206;id=party_B;money=901;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=0;seed=20261206;id=party_B;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261207;id=party_B;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261206;id=party_A;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261206;id=party_B;money=1000000001;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261206;id=party_B;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=65"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261206;id=party_B;money=0900;food=20;ammo=40;parts=5;medicine=2;brothers=4"));
assert(!model.acceptRemote("AS1;seq=2;seed=20261206;id=party_B;money=900;food=20;ammo=40;parts=5;medicine=2;brothers=4;extra=1"));
assert(model.getRemoteAssets().money == 900 && vanillaAssets.money == 1250);

local later = "AS1;seq=2;seed=20261206;id=party_B;money=1000;food=19;ammo=38;parts=4;medicine=2;brothers=4";
assert(model.acceptRemote(later));
assert(!model.acceptRemote(report));
assert(model.getRemoteAssets().money == 1000);

vanillaAssets.money = -1;
assert(model.captureLocal() == null && model.encodeLocal() == null);
print("company assets capture/parser checks passed\n");
