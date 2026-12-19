// Global map rule for player-involved encounters. A stock fight between
// NPCs has no E1 assignment and is intentionally not affected.
this.coop_world_combat_exclusion <- {
    m={Seed=null, Role=null, Revision="0", ByOpponent=null},

    function sync(rt)
    {
        if(rt==null || !("coopNativeLocalPartyId" in rt) || !("coopNativeEncounterSnapshot" in rt))
            return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed();
        if((role!="party_A" && role!="party_B") || seed=="0") return false;
        if(this.m.Seed!=seed || this.m.Role!=role)
        {
            this.m.Seed=seed; this.m.Role=role; this.m.Revision="0"; this.m.ByOpponent={};
        }
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(e==null || this.new("scripts/coop_world_sync").compareDecimal(e.Revision,this.m.Revision)<=0)
            return true; // do not clear a live exclusion on a missing or stale frame
        local next={};
        foreach(v in [e.A,e.B])
            if(v.Id!="0" && v.Opponent!="0") next[v.Opponent] <- v.Id;
        this.m.ByOpponent=next;
        this.m.Revision=e.Revision;
        return true;
    },

    function blocksId(rt,id)
    {
        if(!this.sync(rt) || this.m.ByOpponent==null) return false;
        id=id.tostring();
        return id in this.m.ByOpponent;
    },

    function blocksEntity(rt,world,unit)
    {
        if(unit==null || world==null || !this.sync(rt) || this.m.ByOpponent==null ||
            ("isNull" in unit && unit.isNull())) return false;
        // On the host use the real entity registered with this world, not a
        // dangling weak reference. On the guest stock IDs are not host IDs.
        local u=typeof unit=="instance" && "get" in unit ? unit.get():unit;
        if(u==null || !u.isAlive() || !u.isParty() || u.isLocation() || u.isPlayerControlled() ||
            world.getEntityByID(u.getID())!=u) return false;
        local id=null;
        if(this.m.Role=="party_A") id=u.getID().tostring();
        else if("HostObservation" in u.m && u.m.HostObservation!=null) id=u.m.HostObservation.tostring();
        else if("getCoopHostileId" in u) id=u.getCoopHostileId();
        return id!=null && id in this.m.ByOpponent;
    }
};
