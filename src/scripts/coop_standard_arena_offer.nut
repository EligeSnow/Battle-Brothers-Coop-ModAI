// Post-Preview, host-only verification of the ordinary arena Start intent.
// Does not run the battle, send an invitation, mutate the contract or pay.
this.coop_standard_arena_offer <- {
    function townKey(tile)
    {
        if(tile==null) return null;
        local x=tile.Coords.X,y=tile.Coords.Y;
        if(typeof x!="integer" || typeof y!="integer" || x< -9999 || x>9999 || y< -9999 || y>9999) return null;
        return ((x+9999)*20000+(y+9999)+1).tostring();
    },
    function settings(_p,_const)
    {
        if(typeof _p!="table" || _const==null) return false;
        foreach(k in ["CombatID","TerrainTemplate","LocationTemplate","PlayerDeploymentType",
                      "EnemyDeploymentType","IsUsingSetPlayers","IsFleeingProhibited","IsArenaMode","Players"])
            if(!(k in _p)) return false;
        if(_p.CombatID!="Arena" || _p.TerrainTemplate!="tactical.arena" ||
            typeof _p.LocationTemplate!="table" || !("Template" in _p.LocationTemplate) ||
            typeof _p.LocationTemplate.Template!="array" || _p.LocationTemplate.Template.len()<1 ||
            _p.LocationTemplate.Template[0]!="tactical.arena_floor" ||
            _p.PlayerDeploymentType!=_const.Tactical.DeploymentType.Arena ||
            _p.EnemyDeploymentType!=_const.Tactical.DeploymentType.Arena ||
            _p.IsUsingSetPlayers!=true || _p.IsFleeingProhibited!=true || _p.IsArenaMode!=true ||
            typeof _p.Players!="array" || _p.Players.len()<1 || _p.Players.len()>2) return false;
        return !("IsArenaTournament" in _p) || _p.IsArenaTournament==false;
    },
    function probe(_root,_world,_p,_entry,_const)
    {
        if(_root==null || _world==null || _entry==null ||
           _root.coopNativeLocalPartyId()!="party_A" || _root.coopNativeWorldPhase()!="WORLD" ||
           _root.coopNativePeerLink()!="LIVE" || !this.settings(_p,_const)) return null;
        local c=_world.Contracts.getActiveContract();
        if(c==null || c.getType()!="contract.arena" || c.m.ActiveScreen==null ||
            c.m.ActiveScreen.ID!="Start") return null;
        local home=c.getHome();
        if(home==null || home.isNull() || !c.isPlayerAt(home) || !home.get().isEnterable()) return null;
        local key=this.townKey(home.get().getTile()), contract=c.getID();
        if(key==null || typeof contract!="integer" || contract<1) return null;
        local roster=_world.getPlayerRoster().getAll();
        if(typeof roster!="array" || roster.len()<1 || roster.len()>64) return null;
        local rows=[],slots=[];
        foreach(actor in _p.Players)
        {
            if(actor==null) return null;
            local index=roster.find(actor);
            if(index==null) return null;
            rows.push({Company="party_A",Slot=index+1,Actor=actor});
            slots.push(index+1);
        }
        local proof=_entry.check("standard",rows,_const);
        if(proof==null || proof.Why!="admitted" || proof.Slots.len()!=rows.len()) return null;
        slots.sort();
        return {Town=key,Contract=contract.tostring(),HostSlots=slots};
    }
};