// Ordinary Drive Off Nomads (GOG 1.5.0.15), after the local stock acceptance.
// Local validation only: no acceptance, map/roster mutation, network, battle,
// retirement or settlement. Tent City, ruins, hills and oases are out of scope.
this.coop_nomad_contract_profile <- {
    ContractType="contract.drive_away_nomads",
    LocationType="location.nomad_tents",
    VariantFlags=["IsSandGolems","IsTreasure","IsAssassins","IsNecromancer",
                  "IsFriendlyNomads","IsAttackDialogTriggered"],

    function coord(n)
    {
        return typeof n=="integer" && n>=-999999 && n<=999999;
    },

    function scene(_site,_faction)
    {
        if (_site==null || _faction==null || !_site.isAlive() || !_site.isLocation() ||
            _site.getTypeID()!=this.LocationType || _site.isEnterable() || !_site.isAttackable() ||
            !_site.isDestructible() || _site.isAlliedWithPlayer() ||
            _site.getFaction()!=_faction.getID() || _site.getFlags().get("IsEventLocation") ||
            ("OnDestroyed" in _site.m && _site.m.OnDestroyed!=null)) return null;
        local tile=_site.getTile(), s=_site.getCombatLocation();
        local desert=this.Const.World.TerrainTacticalType.Desert;
        local terrain=this.Const.World.TerrainTacticalTemplate;
        if (tile==null || tile.TacticalType!=desert || terrain[desert]!="tactical.desert" ||
            s==null || s.Template==null || s.Template.len()!=2 ||
            s.Template[0]!="tactical.desert_camp" || s.Template[1]!=null ||
            s.Fortification!=this.Const.Tactical.FortificationType.None ||
            s.CutDownTrees!=false || s.ForceLineBattle!=false ||
            s.ShiftX!=6 || s.ShiftY!=0 || s.AdditionalRadius!=0) return null;
        // Stock WorldState derives owner from the actual local site faction;
        // the cached template OwnedByFaction member may not yet be populated.
        return {Template=s.Template[0],Fallback=null,Fortification=s.Fortification,
            CutDownTrees=s.CutDownTrees,ForceLineBattle=s.ForceLineBattle,ShiftX=s.ShiftX,
            ShiftY=s.ShiftY,AdditionalRadius=s.AdditionalRadius,FactionID=_site.getFaction(),
            Terrain=desert,TerrainTemplate=terrain[desert]};
    },

    function probe(_world,_c)
    {
        if (_world==null || _c==null || _world.Contracts.getActiveContract()!=_c ||
            _c.getType()!=this.ContractType || _c.getActiveState()==null ||
            _c.getActiveState().ID!="Running" || _c.m.Flags==null) return null;
        // This is a post-acceptance fence: several branches are chosen at
        // Offer.end, and FriendlyNomads can occur even at low reputation.
        foreach (flag in this.VariantFlags) if (_c.m.Flags.get(flag)) return null;
        local h=_c.getHome(), d=_c.m.Destination;
        if (h==null || h.isNull() || d==null || d.isNull()) return null;
        local home=h.get(), site=d.get();
        if (home==null || !home.isEnterable() || home.getTile()==null) return null;
        local faction=_world.FactionManager.getFactionOfType(this.Const.FactionType.OrientalBandits);
        local scene=this.scene(site,faction);
        if (scene==null) return null;
        local o=home.getTile().Coords, t=site.getTile().Coords;
        if (!this.coord(o.X) || !this.coord(o.Y) || !this.coord(t.X) || !this.coord(t.Y) ||
            (o.X==t.X && o.Y==t.Y)) return null;
        // No process-local ID is part of canonical objective identity.
        local key={Type=this.ContractType,Kind=this.LocationType,HX=o.X,HY=o.Y,TX=t.X,TY=t.Y};
        return {Objective=key,Scene=scene,Site=site};
    }
};
