// Stock desert tent scene descriptor. Called only after mutual agreement on
// the ordinary contract. This function does not resize or start a battle.
this.coop_nomad_tactical_parameters <- {
    function prepare(_match, _localCatalog, _sender, _wire)
    {
        if (_match==null || !_match.matched() ||
            _localCatalog==null || !("Nomad" in _localCatalog) || !_localCatalog.Nomad)
            return null;
        local _probe=_match.m.Profile.probe(_match.m.World,_match.m.Contract);
        if (_probe==null || _match.m.Site!=_probe.Site || _match.projection(_probe)!=_match.m.Snapshot) return null;
        local offer=this.new("scripts/coop_nomad_defender_offer");
        local str=offer.resolve(_match,_localCatalog,_sender,_wire);
        if (str==null || str.Troops.len()<1 || str.Troops.len()>24) return null;
        local s=_probe.Scene, tile=_probe.Site.getTile();
        if (tile==null || tile.TacticalType!=s.Terrain || tile.Coords.X!=_probe.Objective.TX ||
            tile.Coords.Y!=_probe.Objective.TY || _probe.Site.getFaction()!=s.FactionID) return null;
        local interior=clone this.Const.Tactical.LocationTemplate;
        interior.Template=[s.Template,s.Fallback];
        interior.Fortification=s.Fortification;
        interior.OwnedByFaction=s.FactionID;
        interior.CutDownTrees=s.CutDownTrees;
        interior.ForceLineBattle=s.ForceLineBattle;
        interior.ShiftX=s.ShiftX;
        interior.ShiftY=s.ShiftY;
        interior.AdditionalRadius=s.AdditionalRadius;
        return {Offer=_match.m.Offer,Kind="N",X=tile.Coords.X,Y=tile.Coords.Y,
            Tile=tile,Terrain=s.Terrain,TerrainTemplate=s.TerrainTemplate,Locale=interior,
            Troops=str.Troops,Night=str.Night,Seed=_match.m.Seed};
    }
};
