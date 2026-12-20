// Campaign-side handshake for a host-led location attack. The world UI
// owns click/prompt lifetime; this object owns no native click and no save.
// Only accepted, in-range parties with fresh rosters may produce a launch.
this.coop_location_lobby <- {
    m={ Role=null, Seed=null, LastOffer="0", Ticket=null },

    function configure(_role,_seed)
    {
        if (this.m.Role != null || (_role != "party_A" && _role != "party_B") ||
            typeof _seed != "string" ||
            !this.new("scripts/coop_encounter_snapshot").boundedDecimal(_seed,"18446744073709551615") ||
            _seed == "0") return false;
        this.m.Role=_role;
        this.m.Seed=_seed;
        return true;
    },

    function offerFrom(_wire)
    {
        if (typeof _wire != "string" || _wire.len() > 1620) return null;
        local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(_wire,59);
        if (f.len() != 9 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "LOCATION_PLAN1" ||
            f[3] != "seed="+this.m.Seed || f[4].find("offer=") != 0 ||
            !codec.boundedDecimal(f[4].slice(6),"2147483647") || f[4].slice(6) == "0") return null;
        return f[4].slice(6);
    },

    function stage(_wire,_sites,_world,_time,_hostConsented)
    {
        if (this.m.Role == null || this.m.Ticket != null ||
            (_hostConsented && this.m.Role != "party_A") ||
            (!_hostConsented && this.m.Role != "party_B")) return false;
        local n=this.offerFrom(_wire);
        if (n == null || n.tointeger() <= this.m.LastOffer.tointeger()) return false;
        local model=this.new("scripts/coop_location_encounter_plan");
        local troop=this.new("scripts/coop_hostile_troop_manifest");
        local plan=model.resolve(_wire,this.m.Seed,n,_sites,troop.localCatalog(this.Const.World.Spawn.Troops));
        if (plan == null || !_world.isValidTile(plan.X,plan.Y)) return false;
        this.m.LastOffer=n;
        this.m.Ticket={Plan=plan, Wire=_wire, At=_time.getRealTimeF(), Consent=_hostConsented,
            Declined=false, SentOffer=false, Arm=false, OfferRev=null,
            Roster=null, Own=null, OwnWire=null, SentRoster=false, SentIntent=false, Launched=false};
        return true;
    },

    function answer(_n,_yes,_tile,_world)
    {
        local p=this.m.Ticket;
        if (p == null || this.m.Role != "party_B" || p.Plan.Offer != _n || p.Consent || p.Declined ||
            typeof _yes != "bool") return false;
        if (!_yes)
        {
            p.Declined=true;
            return true;
        }
        local gate=this.new("scripts/coop_location_admission");
        if (!gate.near(_world,p.Plan,_tile)) return false;
        p.Consent=true;
        return true;
    },

    function resetBeforeAdmission(_root)
    {
        local p=this.m.Ticket;
        if (p == null) return true;
        local gate=this.new("scripts/coop_location_admission");
        local view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        if (!gate.available(view) || p.Launched) return false;
        this.m.Ticket=null;
        return true;
    },

    function tick(_root,_world,_time,_tile,_roster)
    {
        local p=this.m.Ticket, role=this.m.Role;
        if (p == null || p.Launched || _root.coopNativeLocalPartyId() != role) return null;
        if (_root.coopNativePeerLink() != "LIVE") return {Status="disconnected"};
        local codec=this.new("scripts/coop_encounter_snapshot"), gate=this.new("scripts/coop_location_admission");
        local view=codec.decode(_root.coopNativeEncounterSnapshot());
        if (view == null) return null;
        local assigned=gate.agreed(view,p.Plan);
        if (assigned == null && !gate.available(view)) return {Status="different-fight"};
        if (assigned == null && _time.getRealTimeF()-p.At > 40.0) return {Status="expired"};
        if (p.Declined) return {Status="declined"};
        if (!p.Consent) return {Status="pending-consent",Offer=p.Plan.Offer,Plan=p.Plan};
        if (!gate.near(_world,p.Plan,_tile)) return {Status="out-of-range"};
        if (role == "party_A" && !p.SentOffer)
        {
            if (p.OfferRev == null)
            {
                local queued=_root.coopNativePublishNpcEntityStream(p.Wire);
                if (queued.find("QUEUED:") == 0) p.OfferRev=queued.slice(7);
                return null;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != p.OfferRev) return null;
            p.SentOffer=true;
        }
        if (p.Roster == null)
        {
            p.Roster=this.new("scripts/coop_tactical_roster_manifest");
            if (!p.Roster.configure(role,this.m.Seed,true)) return {Status="roster-failed"};
            // Keep revisions separate from the bootstrap's first revision.
            local stamp=(p.Plan.Offer.tointeger()+1).tostring();
            if (stamp[0] == 45) return {Status="roster-failed"};
            p.OwnWire=p.Roster.encodeLocal(stamp,_roster);
            p.Own=p.Roster.parseReport(p.OwnWire,role,this.m.Seed);
            if (p.Own == null || p.Own.brothers.len() < 1 || p.Own.brothers.len() > 12)
                return {Status="roster-failed"};
        }
        if (p.Own == null || p.Own.brothers.len() < 1 || p.Own.brothers.len() > 12)
            return {Status="roster-failed"};
        if (!p.SentRoster)
        {
            local sent=role == "party_A" ? _root.coopNativePublishRosterManifest(p.OwnWire) :
                _root.coopNativePublishGuestRosterManifest(p.OwnWire);
            p.SentRoster=sent == "QUEUED";
            return null;
        }
        local remote=role == "party_A" ? _root.coopNativeRemoteGuestRosterManifest() :
            _root.coopNativeRemoteRosterManifest();
        local roster=p.Roster.parseReport(remote,role == "party_A" ? "party_B" : "party_A",this.m.Seed);
        if (roster == null || roster.revision != p.Own.revision || roster.brothers.len() < 1 ||
            roster.brothers.len() > 12) return null;
        if (assigned != null)
        {
            p.Launched=true;
            return {Status="launch", Encounter=assigned, Plan=p.Plan,
                A=role == "party_A" ? p.Own.brothers : roster.brothers,
                B=role == "party_B" ? p.Own.brothers : roster.brothers};
        }
        if (role == "party_A")
        {
            if (!p.Arm)
            {
                p.Arm=_root.coopNativeArmWorldEncounterInbox() == "READY";
                return null;
            }
            local request="CoopWorldEncounterInbox" in _root ?
                _root.CoopWorldEncounterInbox.takeLocation(_root,_time.getRealTimeF(),true) :
                _root.coopNativeTakeGuestWorldEncounter();
            if (request == "UNAVAILABLE") return null;
            if (!gate.hostApprove(p.Plan,request,this.m.Seed,view,_root.coopNativeWorldSnapshot(),
                p.Consent,_tile,_world))
            {
                _root.coopNativeDecideGuestWorldEncounter("dismiss|"+request);
                return {Status="refused"};
            }
            if (_root.coopNativeDecideGuestWorldEncounter("together|"+request).find("ADMITTED:") != 0)
                return {Status="refused"};
        }
        else if (!p.SentIntent)
        {
            local ready=gate.guestIntent(p.Plan,this.m.Seed,view,p.Plan.Offer,p.Consent,_tile,_world);
            p.SentIntent=ready != null && _root.coopNativePublishWorldEncounter(ready) == "QUEUED";
        }
        return null;
    }
};
