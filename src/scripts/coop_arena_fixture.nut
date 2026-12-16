// Optional engine QA; never loaded by an ordinary campaign.
this.coop_arena_fixture <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m = { Role=null, Format="standard", Fighter=null, Opponent=null, Proof=null },
    function configure( _role, _format="standard" ) { this.m.Role = _role; this.m.Format=_format; },

    function generate()
    {
        local tournament = this.m.Format == "tournament";
        this.Math.seedRandomString(tournament ? "BB-COOP-ARENA-TOURNAMENT-1" : "BB-COOP-ARENA-STANDARD-1");
        local map = this.MapGen.get("tactical.arena");
        local floor = this.MapGen.get("tactical.arena_floor");
        local w=map.getMinX(), h=map.getMinY(), rect={X=0,Y=0,W=w,H=h};
        local p=this.Const.Tactical.CombatInfo.getClone();
        p.IsArenaMode = true;
        this.Tactical.resizeScene(w,h);
        map.fill(rect,p);
        floor.fill(rect,p);

        local proofRows=[];
        local positions=[[10,14],[9,15],[10,16]];
        local aCount=tournament ? 3 : 2;
        if (tournament) { positions.push([9,13]); positions.push([10,18]); }
        foreach (i, at in positions)
        {
            this.Tactical.getTileSquare(at[0],at[1]).removeObject();
            local unit=this.Tactical.spawnEntity("scripts/entity/tactical/player",at[0],at[1]-at[0]/2);
            unit.setFaction(this.Const.Faction.Player);
            unit.setScenarioValues();
            unit.setName("Arena fixture " + (i+1));
            unit.getBaseProperties().Initiative = 220 - i;
            unit.getBaseProperties().MeleeSkill = 95;
            unit.getItems().equip(this.new("scripts/items/weapons/boar_spear"));
            if (i < positions.len()-1)
                unit.getItems().equip(this.new("scripts/items/accessory/special/arena_collar_item"));
            unit.getSkills().update();
            proofRows.push({ Company=i < aCount ? "party_A" : "party_B",
                Slot=i < aCount ? i+1 : i-aCount+1, Actor=unit });
        }

        local rule=this.new("scripts/coop_arena_native_entry");
        if (rule.check(this.m.Format,proofRows,this.Const).Why != "collar") throw "ARENA_QA_COLLAR_REQUIRED";
        proofRows[proofRows.len()-1].Actor.getItems().equip(this.new("scripts/items/accessory/special/arena_collar_item"));
        local admission=rule.check(this.m.Format,proofRows,this.Const);
        if (admission.Why != "admitted" || admission.Slots.len() != positions.len())
            throw "ARENA_QA_INVALID_SHARED_LINEUP";
        local overflow=clone proofRows;
        overflow.push(proofRows[0]);
        if (rule.check(this.m.Format,[proofRows[0],proofRows[0]],this.Const).Why != "duplicate" ||
            rule.check(this.m.Format,overflow,this.Const).Why != "capacity" ||
            (tournament && rule.check("standard",proofRows,this.Const).Why != "capacity"))
            throw "ARENA_QA_DUPLICATE_OR_CAPACITY";
        this.m.Proof="AR1;format="+this.m.Format+";slots=";
        foreach (i, slot in admission.Slots) this.m.Proof += (i == 0 ? "" : ",") + slot;
        local expected=tournament ? "party_A:1,party_A:2,party_A:3,party_B:1,party_B:2" : "party_A:1,party_A:2,party_B:1";
        if (this.m.Proof != "AR1;format="+this.m.Format+";slots="+expected) throw "ARENA_QA_MIXED_OWNERS";

        this.Tactical.getTileSquare(11,14).removeObject();
        local foe=this.Tactical.spawnEntity("scripts/entity/tactical/enemies/bandit_thug",11,9);
        foe.setFaction(this.Const.Faction.Bandits);
        foe.getBaseProperties().Initiative = 1;
        foe.getItems().clear();
        foe.getItems().equip(this.new("scripts/items/weapons/wooden_stick"));
        foe.getSkills().update();
        foe.setHitpoints(1);
        this.m.Fighter=proofRows[0].Actor;
        this.m.Opponent=foe;
        this.Stash.setLocked(true);
    }
});
