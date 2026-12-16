// QA-only encounter assembled from the real campaign roster manifests.
// Fighters are initialized test representations, not AC1-restored actors.
this.coop_campaign_battle_qa <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m = { Plan = null, Rows = null },
    function configure( _plan ) { this.m.Plan = _plan; },
    function getQARows() { return this.m.Rows; },
    function generate()
    {
        local plan = this.m.Plan;
        if (plan == null || plan.A.len() != 3 || plan.B.len() != 3) throw "campaign-fixture-roster";
        this.Math.seedRandomString("BB-QA-CAMPAIGN-ENCOUNTER-1");
        local map = this.MapGen.get("tactical.combat_basics");
        local w = map.getMinX(), h = map.getMinY();
        this.Tactical.resizeScene(w,h);
        map.fill({X=0,Y=0,W=w,H=h},null);
        this.m.Rows = [];
        for (local side = 0; side < 2; side = ++side)
        {
            local company = side == 0 ? "party_A" : "party_B";
            local list = side == 0 ? plan.A : plan.B;
            for (local i = 0; i < list.len(); i = ++i)
            {
                local x = side == 0 ? 11 : 13;
                local y = 14+i;
                this.Tactical.getTileSquare(x,y).removeObject();
                local actor = this.Tactical.spawnEntity("scripts/entity/tactical/player", x, y-x/2);
                actor.setFaction(this.Const.Faction.Player);
                actor.setScenarioValues();
                actor.setName(list[i].name);
                actor.getItems().equip(this.new("scripts/items/armor/sackcloth"));
                actor.getItems().equip(this.new("scripts/items/weapons/boar_spear"));
                this.m.Rows.push({ Company = company, Slot = i+1, NameHex = list[i].nameHex, Actor = actor });
            }
        }
        this.Tactical.getTileSquare(19,15).removeObject();
        local enemy = this.Tactical.spawnEntity("scripts/entity/tactical/enemies/bandit_thug",19,15-19/2);
        enemy.setFaction(this.Const.Faction.Bandits);
        enemy.getBaseProperties().Initiative = 20;
        this.Stash.setLocked(true);
        this.logInfo("COOP_QA_CAMPAIGN_TACTICAL_SPAWNED fighters=" + this.m.Rows.len());
    }
});
