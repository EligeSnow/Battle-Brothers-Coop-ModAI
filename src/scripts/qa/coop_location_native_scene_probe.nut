// Test scenario only: render a stock ruin and instantiate the authenticated
// defenders to prove both engines build the same scene. No combat or save.
this.coop_location_native_scene_probe <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m={ Plan=null, Seed=null, Role=null },
    function configure(_plan,_seed,_role)
    {
        this.m.Plan=_plan;
        this.m.Seed=_seed;
        this.m.Role=_role;
    },

    function generate()
    {
        local map=this.new("scripts/coop_location_tactical_map");
        local data=map.generate(this.m.Plan,this.m.Seed);
        if (data == null || data.CampObstacles < 1) throw "LOCATION_MAP_QA_GEOMETRY";
        local defenders=map.spawnDefenders(this.m.Plan,data,this.m.Seed);
        if (defenders == null || defenders.len() != this.m.Plan.Troops.len())
            throw "LOCATION_MAP_QA_DEFENDERS";
        local mark=this.m.Plan.Kind+","+data.Width+","+data.Height+","+data.TerrainDigest+","+
            data.CampObstacles+","+defenders.len();
        local armed=0;
        foreach(d in defenders)
        {
            local xy=d.Actor.getTile().SquareCoords;
            local kit=d.Actor.getItems(), weapon=kit.getItemAtSlot(this.Const.ItemSlot.Mainhand);
            if (weapon != null) ++armed;
            mark+="|"+d.Slot+","+d.Declared.Type+","+d.Declared.Variant+","+
                xy.X+","+xy.Y+","+d.Actor.getHitpoints()+","+(weapon == null ? 0 : weapon.ClassNameHash)+","+
                d.Actor.getArmor(this.Const.BodyPart.Head).tointeger()+","+
                d.Actor.getArmor(this.Const.BodyPart.Body).tointeger();
        }
        if (armed == 0) throw "LOCATION_MAP_QA_NO_STOCK_EQUIPMENT";
        local start=null;
        for(local x=2;x<8 && start == null;++x)
            for(local y=2;y<data.Height-2 && start == null;++y)
            {
                local tile=this.Tactical.getTileSquare(x,y);
                if (tile != null && tile.IsEmpty && tile.Type != this.Const.Tactical.TerrainType.Impassable)
                    start=tile;
            }
        if (start == null) throw "LOCATION_MAP_QA_ATTACKER";
        local xy=start.SquareCoords;
        local observer=this.Tactical.spawnEntity("scripts/entity/tactical/player",xy.X,xy.Y-xy.X/2);
        observer.setFaction(this.Const.Faction.Player);
        observer.setScenarioValues();
        observer.setName("Co-op test observer");
        this.logInfo("COOP_LOCATION_MAP_PASS role="+this.m.Role+" "+mark);
    }
});
