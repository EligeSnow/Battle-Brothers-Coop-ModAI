// Host sends only the pinned camp's stock catalogue tokens. A manifest is
// bound to the exact authenticated match; the transport still authenticates
// the peer and must not forward messages from another native session.
this.coop_nomad_defender_offer <- {
    function current(_match,_catalog)
    {
        return _match!=null && _match.matched() && _catalog!=null &&
            ("Nomad" in _catalog) && _catalog.Nomad;
    },

    function hostOffer(_match,_catalog)
    {
        if (!this.current(_match,_catalog) || _match.m.Role!="party_A") return null;
        local codec=this.new("scripts/coop_hostile_troop_manifest");
        local rows=_match.m.Site.getTroops();
        if (typeof rows!="array") return null;
        foreach(t in rows)
            if (t==null || ("Callback" in t && t.Callback!=null) || ("Name" in t && t.Name!="")) return null;
        local time=_match.m.World.getTime();
        if (time==null || typeof time.IsDaytime!="bool") return null;
        local roster=codec.captureRows(_match.m.Offer,rows,_catalog);
        return roster==null ? null : _match.document("party_A",true)+"\n"+(time.IsDaytime?"day\n":"night\n")+roster;
    },

    function resolve(_match,_catalog,_sender,_wire)
    {
        if (!this.current(_match,_catalog) || _sender!="party_A" ||
            typeof _wire!="string" || _wire.len()>1717) return null;
        local prefix=_match.document("party_A",true)+"\n";
        if (_wire.len()<=prefix.len() || _wire.slice(0,prefix.len())!=prefix) return null;
        local codec=this.new("scripts/coop_hostile_troop_manifest");
        local rest=_wire.slice(prefix.len()), night=false;
        if (rest.find("day\n")==0) rest=rest.slice(4);
        else if (rest.find("night\n")==0) { night=true; rest=rest.slice(6); }
        else return null;
        local troops=codec.decode(rest,_match.m.Offer,_catalog);
        return troops==null?null:{Troops=troops,Night=night};
    }
};
