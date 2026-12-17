// Read-only rendezvous for an explicitly shared, already-active Nomad task.
// Caller owns authenticated delivery, replay-safe offer nonces and admission.
// A READY here is a scoped objective match, not a battle grant or a payout.
this.coop_nomad_live_match <- {
    m={RT=null,World=null,Profile=null,Contract=null,Site=null,Seed=null,Role=null,
        Offer=null,Nonce=null,Snapshot=null,PeerReady=false,Declined=false},

    function bounded(_s,_max)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>_max.len() || _s[0]==48) return false;
        foreach(c in _s) if(c<48 || c>57) return false;
        return _s.len()<_max.len() || _s<=_max;
    },

    function projection(_probe)
    {
        if(_probe==null || _probe.Site==null) return null;
        local o=_probe.Objective, s=_probe.Scene;
        if(o.Type!="contract.drive_away_nomads" || o.Kind!="location.nomad_tents" ||
           s.Template!="tactical.desert_camp" || s.Fallback!=null || s.Fortification!=0 ||
           s.CutDownTrees!=false || s.ForceLineBattle!=false || s.ShiftX!=6 || s.ShiftY!=0 ||
           s.AdditionalRadius!=0 || s.Terrain!=22 || s.TerrainTemplate!="tactical.desert") return null;
        foreach(n in [o.HX,o.HY,o.TX,o.TY])
            if(typeof n!="integer" || n < -999999 || n>999999) return null;
        if(o.HX==o.TX && o.HY==o.TY) return null;
        // Never serialize the site, native contract/town ID, or local faction.
        return ";objective="+o.Type+","+o.Kind+","+o.HX+","+o.HY+","+o.TX+","+o.TY+
            ";scene=desert_tents_ordinary_1";
    },

    function open(_rt,_world,_contract,_profile,_offer,_nonce,_explicitShare)
    {
        if(this.m.RT!=null || _explicitShare!=true || _rt==null || _world==null ||
           _contract==null || _profile==null || !this.bounded(_offer,"2147483647") ||
           !this.bounded(_nonce,"18446744073709551615")) return false;
        local seed=_rt.coopNativeSessionSeed(), role=_rt.coopNativeLocalPartyId();
        if(!this.bounded(seed,"18446744073709551615") ||
           (role!="party_A" && role!="party_B") || _rt.coopNativePeerLink()!="LIVE") return false;
        local probe=_profile.probe(_world,_contract), snapshot=this.projection(probe);
        if(snapshot==null) return false;
        local m=this.m;
        m.RT=_rt;m.World=_world;m.Profile=_profile;m.Contract=_contract;m.Site=probe.Site;
        m.Seed=seed;m.Role=role;m.Offer=_offer;m.Nonce=_nonce;m.Snapshot=snapshot;
        return true;
    },

    function current()
    {
        local m=this.m;
        if(m.RT==null || m.Declined) return false;
        if(m.RT.coopNativeSessionSeed()!=m.Seed || m.RT.coopNativeLocalPartyId()!=m.Role ||
           m.RT.coopNativePeerLink()!="LIVE")
        {
            m.Declined=true;m.PeerReady=false;return false;
        }
        local p=m.Profile.probe(m.World,m.Contract);
        if(p==null || p.Site!=m.Site || this.projection(p)!=m.Snapshot)
        {
            // Terminal: reselecting a stock contract or recycling its ID
            // cannot inherit the prior local click or peer READY.
            m.Declined=true;m.PeerReady=false;return false;
        }
        return true;
    },

    function document(_role,_ready)
    {
        local m=this.m;
        if(m.Seed==null) return null;
        return "NOM1;ready="+(_ready?1:0)+";seed="+m.Seed+";offer="+m.Offer+
            ";nonce="+m.Nonce+";role="+_role+m.Snapshot;
    },

    function localReady()
    {
        return this.current()?this.document(this.m.Role,true):null;
    },

    function decline()
    {
        local m=this.m;
        if(m.RT==null) return null;
        m.Declined=true;m.PeerReady=false;
        return this.document(m.Role,false);
    },

    // _authenticatedRole is trusted transport metadata, not payload text.
    function observe(_authenticatedRole,_text)
    {
        local m=this.m, peer=m.Role=="party_A"?"party_B":"party_A";
        if(!this.current() || _authenticatedRole!=peer || typeof _text!="string" || _text.len()>250) return false;
        if(_text==this.document(peer,false))
        {
            m.Declined=true;m.PeerReady=false;return true;
        }
        if(_text!=this.document(peer,true)) return false;
        m.PeerReady=true;
        return true;
    },

    function matched(){return this.current() && this.m.PeerReady;}
};

