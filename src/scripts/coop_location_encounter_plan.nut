// First bounded location encounter plan. The receiving peer resolves a local
// stock location via type and tile, never by the sender's engine entity ID.
// A plan is not consent, battle admission, a spawn command or a result.
this.coop_location_encounter_plan <- {
    function kind(_site)
    {
        if (_site == null || !_site.isAlive() || !_site.isLocation() ||
            _site.isEnterable() || !_site.isAttackable() || _site.isAlliedWithPlayer()) return null;
        switch (_site.getTypeID())
        {
        case "location.bandit_ruins": return "R";
        case "location.bandit_camp": return "C";
        case "location.bandit_hideout": return "H";
        }
        return null;
    },

    function scene(_site,_kind)
    {
        local location=_site.getCombatLocation();
        if (location == null || location.Template == null || location.Template.len() < 2)
            return null;
        local expected=_kind == "R" ? "tactical.ruins" : "tactical.human_camp";
        local secondary=_kind == "R" ? "tactical.human_camp" : null;
        local types=this.Const.Tactical.FortificationType;
        local fort=_kind == "R" ? types.WallsAndPalisade :
            (_kind == "C" ? types.Palisade : types.None);
        if (location.Template[0] != expected || location.Template[1] != secondary ||
            location.Fortification != fort || location.ForceLineBattle || !location.CutDownTrees)
            return null;
        // These are resolved from the local stock engine, not accepted from
        // peers. The mirrored site is never asked to generate its defenders.
        return { Template=expected, Fallback=secondary, Fort=fort };
    },

    function capture(_site,_seed,_offer,_catalog)
    {
        local k=this.kind(_site), codec=this.new("scripts/coop_encounter_snapshot");
        if (k == null || typeof _seed != "string" || !codec.boundedDecimal(_seed,"18446744073709551615") ||
            _seed == "0" || typeof _offer != "string" || !codec.boundedDecimal(_offer,"2147483647") ||
            _offer == "0" || this.scene(_site,k) == null)
            return null;
        local id=_site.getID(), tile=_site.getTile();
        if (id <= 0 || tile == null) return null;
        local manifest=this.new("scripts/coop_hostile_troop_manifest");
        local native=_site.getTroops();
        if (native == null) return null;
        foreach(t in native)
        {
            // Quest-specific scripts and custom names need their own adapter.
            if (("Callback" in t && t.Callback != null) || ("Name" in t && t.Name != "")) return null;
        }
        local roster=manifest.captureRows(id.tostring(),native,_catalog);
        if (roster == null) return null;
        local p=tile.Coords;
        return "NPSB1;rev=0;LOCATION_PLAN1;seed="+_seed+";offer="+_offer+
            ";site="+k+","+p.X+","+p.Y+","+tile.TacticalType+";night="+
            (this.World.getTime().IsDaytime ? 0 : 1)+";"+roster.slice(4);
    },

    function resolve(_wire,_seed,_offer,_sites,_catalog)
    {
        if (typeof _wire != "string" || _wire.len() > 1620 || _sites == null ||
            typeof _seed != "string" || typeof _offer != "string") return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(_wire,59);
        if (!c.boundedDecimal(_seed,"18446744073709551615") || _seed == "0" ||
            !c.boundedDecimal(_offer,"2147483647") || _offer == "0" ||
            f.len() != 9 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "LOCATION_PLAN1" ||
            f[3] != "seed="+_seed || f[4] != "offer="+_offer || f[5].find("site=") != 0 ||
            (f[6] != "night=0" && f[6] != "night=1") ||
            f[7].find("opponent=") != 0 || f[8].find("troops=") != 0) return null;
        local q=c.pieces(f[5].slice(5),44), id=f[7].slice(9);
        if (q.len() != 4 || (q[0] != "R" && q[0] != "C" && q[0] != "H") ||
            !c.boundedDecimal(q[3],"255") || !c.boundedDecimal(id,"2147483647") || id == "0")
            return null;
        local m=this.new("scripts/coop_world_sync"), x=m.parseTileCoordinate(q[1]), y=m.parseTileCoordinate(q[2]);
        if (x == null || y == null) return null;
        local witness=null;
        foreach (candidate in _sites)
        {
            if (this.kind(candidate) != q[0]) continue;
            local tile=candidate.getTile();
            if (tile == null || tile.Coords.X != x || tile.Coords.Y != y) continue;
            if (witness != null) return null;
            witness=candidate;
        }
        if (witness == null || witness.getTile().TacticalType != q[3].tointeger()) return null;
        local scene=this.scene(witness,q[0]);
        local manifest=this.new("scripts/coop_hostile_troop_manifest");
        local troops=manifest.decode("HT1;"+f[7]+";"+f[8],id,_catalog);
        if (scene == null || troops == null) return null;
        return { Site=this.WeakTableRef(witness), Opponent=id, Offer=_offer, Kind=q[0],
            X=x, Y=y, Terrain=q[3].tointeger(), Night=f[6] == "night=1", Scene=scene, Troops=troops };
    }
};
