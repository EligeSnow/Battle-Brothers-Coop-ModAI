// Isolated synthetic scene: the shipping campaign does not load this scenario.
this.coop_scoped_battle_fixture <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m = { Role = null, Fighter = null, Opponent = null },
    function configure( _role ) { this.m.Role = _role; },
    function generate()
    {
        local guest = this.m.Role == "party_B";
        this.Math.seedRandomString(guest ? "BB-SCOPED-GUEST" : "BB-SCOPED-HOST");
        local map = this.MapGen.get("tactical.combat_basics");
        local w = map.getMinX(), h = map.getMinY();
        this.Tactical.resizeScene(w,h);
        map.fill({X=0,Y=0,W=w,H=h},null);
        this.Tactical.getTileSquare(10,14).removeObject();
        this.Tactical.getTileSquare(11,14).removeObject();
        local fighter = this.Tactical.spawnEntity("scripts/entity/tactical/player",10,9);
        fighter.setFaction(this.Const.Faction.Player);
        fighter.setScenarioValues();
        fighter.setName(guest ? "Guest fixture" : "Host fixture");
        fighter.getBaseProperties().Initiative = 220;
        fighter.getBaseProperties().MeleeSkill = 95;
        fighter.getItems().equip(this.new("scripts/items/weapons/boar_spear"));
        fighter.getSkills().update();
        local script = guest ? "scripts/entity/tactical/enemies/bandit_raider" : "scripts/entity/tactical/enemies/bandit_thug";
        local enemy = this.Tactical.spawnEntity(script,11,9);
        enemy.setFaction(this.Const.Faction.Bandits);
        enemy.getBaseProperties().Initiative = 1;
        enemy.getItems().clear();
        enemy.getItems().equip(this.new("scripts/items/weapons/wooden_stick"));
        enemy.getSkills().update();
        enemy.setHitpoints(guest ? 37 : 1);
        this.m.Fighter = fighter;
        this.m.Opponent = enemy;
        this.Stash.setLocked(true);
    }
});
