// Post-Preview: bind standard-arena invitations to the actual local town.
// A partner need not hold a contract. Native actor data, not a received
// claim about equipment, approves the local slots.
this.coop_arena_venue_witness <- {
    function town(_state,_world,_keys)
    {
        if(_state==null || _world==null || _keys==null) return null;
        local t=_state.getCurrentTown();
        if(t==null || !t.isEnterable() || t.getTile()==null) return null;
        local current=_world.getPlayerEntity(), at=current==null ? null:current.getTile();
        if(at==null || at.getDistanceTo(t.getTile())>1) return null;
        local venue=t.getBuilding("building.arena");
        if(venue==null || venue.getID()!="building.arena" ||
            t.hasSituation("situation.arena_tournament")) return null;
        return _keys.townKey(t.getTile());
    },
    function slots(_world,_role,_selected,_entry,_const)
    {
        if(_world==null || (_role!="party_A" && _role!="party_B") || _entry==null ||
            typeof _selected!="array" || _selected.len()<1 || _selected.len()>2) return false;
        local actual=_world.getPlayerRoster().getAll();
        if(typeof actual!="array" || actual.len()>64) return false;
        local rows=[], previous=0;
        foreach(slot in _selected)
        {
            if(typeof slot!="integer" || slot<=previous || slot>actual.len()) return false;
            previous=slot;
            rows.push({Company=_role,Slot=slot,Actor=actual[slot-1]});
        }
        local proof=_entry.check("standard",rows,_const);
        return proof!=null && proof.Why=="admitted" && proof.Slots.len()==rows.len();
    }
};