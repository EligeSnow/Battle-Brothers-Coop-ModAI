// Assemble the two projected companies and one native bandit garrison.
// Entrance approval and agreed victory happen outside this scenario.
this.coop_location_siege_scene <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m={ Plan=null, Seed=null, Role=null, A=null, B=null, Rows=null, Enemies=null, DepartureAliases=null },
    function configure(_plan,_seed,_role,_a,_b,_aliases=null)
    {
        if (_plan == null || typeof _a != "array" || typeof _b != "array" ||
            _a.len() > 12 || _b.len() > 12 ||
            (_role != "party_A" && _role != "party_B")) return false;
        local kind=typeof _plan=="table" && "Kind" in _plan ? _plan.Kind : "";
        if(kind=="npc_stock_intervention")
        {
            if(_role=="party_A" ? (_a.len()<1 || _b.len()!=0) : (_b.len()<1 || _a.len()!=0)) return false;
        }
        else if(_b.len()<1 || (kind=="guest_stock_defense" ? (_a.len()!=0 || _role!="party_B") : _a.len()<1))
            return false;
        this.m.Plan=_plan;
        this.m.Seed=_seed;
        this.m.Role=_role;
        this.m.A=_a;
        this.m.B=_b;
        this.m.DepartureAliases=_aliases;
        return true;
    },

    function getQARows() { return this.m.Rows; },
    function getQAEnemy() { return this.m.Enemies == null ? null : this.m.Enemies[0].Actor; },

    function prepareBattlefield(_map)
    {
        return _map.generate(this.m.Plan,this.m.Seed);
    },

    function prepareDefenders(_map,_terrain)
    {
        return _map.spawnDefenders(this.m.Plan,_terrain,this.m.Seed,this.m.DepartureAliases);
    },

    function prepareTurnOrder() {}

    function partyTile(_terrain,_company,_slot,_original) { return _original; },

    function generate()
    {
        local map=this.new("scripts/coop_location_tactical_map");
        local terrain=this.prepareBattlefield(map);
        if (terrain == null) throw "LOCATION_SIEGE_MAP";
        local defenders=this.prepareDefenders(map,terrain);
        if (defenders == null) throw "LOCATION_SIEGE_DEFENDERS";
        local places=[];
        // Both companies deploy on the near side in adjacent groups.
        // Leave the stock scenery and all occupied cells intact.
        for (local y=terrain.Height/2-5;y<=terrain.Height/2+5;++y)
            for (local x=6;x>=3;--x)
            {
                local t=this.Tactical.getTileSquare(x,y);
                if (t != null && t.IsEmpty && t.Type != this.Const.Tactical.TerrainType.Impassable)
                    places.push(t.SquareCoords);
            }
        if (places.len() < this.m.A.len()+this.m.B.len()) throw "LOCATION_SIEGE_PARTY_DEPLOYMENT";
        this.m.Rows=[];
        this.m.Enemies=defenders;
        local kit=this.new("scripts/coop_tactical_starter_kit");
        local vitals=this.new("scripts/coop_tactical_vitals_projection");
        if (!kit.configure()) throw "LOCATION_SIEGE_KIT_CONFIG";
        local at=0, witness=""+terrain.Width+","+terrain.Height+","+terrain.TerrainDigest;
        foreach (side in [this.m.A,this.m.B])
        {
            local company=side == this.m.A ? "party_A" : "party_B";
            foreach (i,row in side)
            {
                local xy=this.partyTile(terrain,company,i+1,places[at++]);
                if(xy==null) throw "LOCATION_SIEGE_PARTY_TILE";
                this.Math.seedRandomString("BB-LOCATION-ATTACKER:"+this.m.Seed+":"+this.m.Plan.Offer+":"+company+":"+(i+1));
                local actor=this.Tactical.spawnEntity("scripts/entity/tactical/player",xy.X,xy.Y-xy.X/2);
                if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap())
                    throw "LOCATION_SIEGE_PARTY_SPAWN";
                actor.setFaction(this.Const.Faction.Player);
                actor.setScenarioValues();
                actor.setName(row.name);
                local worn=kit.apply(actor,row.items);
                if (worn == null || vitals.apply(actor,row) == null)
                    throw "LOCATION_SIEGE_PARTY_PROJECTION";
                this.m.Rows.push({ Company=company,Slot=i+1,NameHex=row.nameHex,
                    WorldActorId=row.id,Kit=worn,Actor=actor });
                witness+="|"+company+":"+(i+1)+","+xy.X+","+xy.Y+","+actor.getHitpoints();
            }
        }
        foreach (d in defenders)
        {
            local xy=d.Actor.getTile().SquareCoords;
            local hand=d.Actor.getItems().getItemAtSlot(this.Const.ItemSlot.Mainhand);
            witness+="|E:"+d.Slot+","+d.Declared.Type+","+d.Declared.Variant+","+
                xy.X+","+xy.Y+","+d.Actor.getHitpoints()+","+(hand == null ? 0 : hand.ClassNameHash);
        }
        this.prepareTurnOrder();
        this.logInfo("COOP_LOCATION_SIEGE_SPAWN_PASS role="+this.m.Role+" "+witness);
        this.Stash.setLocked(true);
    }
});
