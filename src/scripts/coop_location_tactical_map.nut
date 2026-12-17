// Deterministic stock battleground for a locally verified location plan.
// No packet may choose a script path, tile object, native entity ID, or seed
// other than the authenticated session identity and verified location key.
this.coop_location_tactical_map <- {
    function generate(_plan,_seed)
    {
        if (_plan == null || _plan.Site == null || _plan.Site.isNull() ||
            typeof _seed != "string" || _plan.Troops.len() < 1 ||
            _plan.Troops.len() > 24) return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (!codec.boundedDecimal(_seed,"18446744073709551615") || _seed == "0") return null;
        local site=_plan.Site.get(), tile=site.getTile();
        local input=this.new("scripts/coop_location_encounter_plan");
        if (input.kind(site) != _plan.Kind || tile == null || tile.Coords.X != _plan.X ||
            tile.Coords.Y != _plan.Y || tile.TacticalType != _plan.Terrain) return null;
        local ok=input.scene(site,_plan.Kind);
        if (ok == null || _plan.Scene.Template != ok.Template || _plan.Scene.Fallback != ok.Fallback ||
            _plan.Scene.Fort != ok.Fort) return null;
        local templates=this.Const.World.TerrainTacticalTemplate;
        if (_plan.Terrain < 1 || _plan.Terrain >= templates.len() || templates[_plan.Terrain] == "")
            return null;
        local props=this.Const.Tactical.CombatInfo.getClone(), interior=clone this.Const.Tactical.LocationTemplate;
        interior.Template=[ok.Template,ok.Fallback];
        interior.Fortification=ok.Fort;
        interior.OwnedByFaction=this.Const.Faction.Bandits;
        interior.CutDownTrees=true;
        if (interior.Fortification == this.Const.Tactical.FortificationType.None)
            interior.ShiftX=0;
        props.Tile=tile;
        props.IsAttackingLocation=true;
        props.LocationTemplate=interior;
        props.TerrainTemplate=templates[_plan.Terrain];
        return this.paint(_plan,_seed,props);
    },

    // Separate entry: only an admitted stock Nomad contract may prepare
    // this scene. The generic brigand plan decoder and route stay unchanged.
    function generateNomad(_match,_catalog,_sender,_wire)
    {
        local adapter=this.new("scripts/coop_nomad_tactical_parameters");
        local plan=adapter.prepare(_match,_catalog,_sender,_wire);
        if (plan==null) return null;
        local props=this.Const.Tactical.CombatInfo.getClone();
        props.Tile=plan.Tile;
        props.IsAttackingLocation=true;
        props.LocationTemplate=plan.Locale;
        props.TerrainTemplate=plan.TerrainTemplate;
        local data=this.paint(plan,plan.Seed,props);
        if (data!=null) data.NomadScene <- {Plan=plan,Match=_match,SlotPacket=_wire};
        return data;
    },

    function paint(_plan,_seed,props)
    {
        local interior=props.LocationTemplate;
        local terrainMap=this.MapGen.get(props.TerrainTemplate), building=this.MapGen.get(interior.Template[0]);
        if (terrainMap == null || building == null) return null;
        local w=terrainMap.getMinX(), h=terrainMap.getMinY();
        if (w < 20 || h < 20 || w > 96 || h > 96 ||
            w/2+interior.ShiftX >= w-2) return null;
        // The local native ID and current clock can be different between
        // peers; neither is allowed to change this tactical map.
        this.Math.seedRandomString("BB-LOCATION-MAP:"+_seed+":"+_plan.Offer+":"+
            _plan.Kind+":"+_plan.X+":"+_plan.Y+":"+_plan.Terrain);
        this.Tactical.resizeScene(w,h);
        local rect={X=0,Y=0,W=w,H=h};
        terrainMap.fill(rect,props);
        terrainMap.campify(rect,interior);
        building.fill(rect,interior);
        local center=this.Tactical.getTileSquare(w/2+interior.ShiftX,h/2+interior.ShiftY);
        if (center == null) return null;
        local candidates=[], digest=0, blocked=0;
        local radius=this.Const.Tactical.Settings.CampRadius;
        for(local x=0;x<w;++x)
        {
            for(local y=0;y<h;++y)
            {
                local t=this.Tactical.getTileSquare(x,y);
                local free=t.IsEmpty && t.Type != this.Const.Tactical.TerrainType.Impassable;
                digest=(digest*31+t.Type*17+t.Level*7+(free ? 1 : 0))%65521;
                local d=center.getDistanceTo(t);
                if (!free && d <= radius) ++blocked;
                if (free && d < radius && x >= 1 && x < w-1 && y >= 1 && y < h-1)
                    candidates.push({X=x,Y=y,Dist=d,Tile=t.ID});
            }
        }
        candidates.sort(function(a,b){
            if (a.Dist != b.Dist) return a.Dist < b.Dist ? -1 : 1;
            if (a.X != b.X) return a.X < b.X ? -1 : 1;
            return a.Y == b.Y ? 0 : (a.Y < b.Y ? -1 : 1);
        });
        if (candidates.len() < _plan.Troops.len()) return null;
        local places=candidates.slice(0,_plan.Troops.len());
        return { Width=w, Height=h, TerrainDigest=digest, CampObstacles=blocked, Places=places };
    },

    function spawnNomadDefenders(_match,_catalog,_sender,_wire,_generated)
    {
        if (_generated==null || !("NomadScene" in _generated) ||
            _generated.NomadScene.Match!=_match || _generated.NomadScene.SlotPacket!=_wire)
            return null;
        local plan=this.new("scripts/coop_nomad_tactical_parameters").prepare(_match,_catalog,_sender,_wire);
        local painted=_generated.NomadScene.Plan;
        if (plan==null || plan.Tile!=painted.Tile || plan.Locale.OwnedByFaction!=painted.Locale.OwnedByFaction)
            return null;
        return this.placeDefenders(plan,_generated,plan.Seed,plan.Locale.OwnedByFaction);
    },

    function spawnDefenders(_plan,_generated,_seed,_aliases=null)
    {
        return this.placeDefenders(_plan,_generated,_seed,this.Const.Faction.Bandits,_aliases);
    },

    function placeDefenders(_plan,_generated,_seed,_faction,_aliases=null)
    {
        if (_generated == null || _plan == null ||
            _generated.Places.len() != _plan.Troops.len()) return null;
        if (typeof _seed != "string" || !("Night" in _plan) || typeof _plan.Night != "bool") return null;
        local defenders=[];
        foreach(i,where in _generated.Places)
        {
            local declared=_plan.Troops[i], tile=this.Tactical.getTileSquare(where.X,where.Y);
            if (tile == null || !tile.IsEmpty || tile.ID != where.Tile) return null;
            // Troop script was resolved against the local stock catalogue.
            this.Math.seedRandomString("BB-LOCATION-DEFENDER:"+_seed+":"+_plan.Offer+":"+
                _plan.X+":"+_plan.Y+":"+(i+1));
            local path=_aliases==null?declared.Script:_aliases.resolve(declared.Script);
            local actor=this.Tactical.spawnEntity(path,where.X,where.Y-where.X/2);
            if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() ||
                actor.getTile().ID != where.Tile) return null;
            actor.setFaction(_faction);
            // Stock setupEntity ordering, without a mutable local WorldTroop
            // association or callbacks. Night is part of the authority plan.
            if (declared.Variant != 0) actor.makeMiniboss();
            actor.assignRandomEquipment();
            if (_plan.Night && actor.getBaseProperties().IsAffectedByNight)
                actor.getSkills().add(this.new("scripts/skills/special/night_effect"));
            actor.getSkills().update();
            defenders.push({Slot=i+1,Actor=actor,Declared=declared});
        }
        return defenders;
    }
};
