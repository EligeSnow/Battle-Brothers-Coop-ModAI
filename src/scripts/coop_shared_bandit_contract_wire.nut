// Deterministic envelopes for the existing native guest contract-vote lane
// and authenticated host NpcEntityStream. No IO here: the live coordinator
// must exclusively demultiplex these documents and await the host decision
// ACK before starting native contracts or admitting the siege.
this.coop_shared_bandit_contract_wire <- {
    function positive(_number,_max)
    {
        return typeof _number == "string" && _number != "0" &&
            this.new("scripts/coop_encounter_snapshot").boundedDecimal(_number,_max);
    },

    function available(_rt,_role)
    {
        if (_rt == null || _rt.coopNativeLocalPartyId() != _role ||
            _rt.coopNativeWorldPhase() != "WORLD" || _rt.coopNativePeerLink() != "LIVE") return false;
        // The native legacy phase may still say WORLD during a scoped fight.
        // Do not share tactical input while either scoped actor is fighting.
        local view=this.new("scripts/coop_encounter_snapshot").decode(_rt.coopNativeEncounterSnapshot());
        return view != null && view.A.Id == "0" && view.B.Id == "0";
    },

    function make(_seed,_offer,_rev,_nonce,_obj,_policy)
    {
        if (_policy == null || !this.positive(_seed,"18446744073709551615") ||
            !this.positive(_offer,"2147483647") || !this.positive(_rev,"18446744073709551615") ||
            !this.positive(_nonce,"18446744073709551615")) return null;
        local key=_policy.objectiveKey(_obj);
        if (key == null) return null;
        return {Seed=_seed,Offer=_offer,Revision=_rev,Nonce=_nonce,Objective=clone _obj,Key=key};
    },

    function signature(_p)
    {
        return ";seed="+_p.Seed+";rev="+_p.Revision+";offer="+_p.Offer+
            ";nonce="+_p.Nonce+";objective="+_p.Key;
    },

    function proposalText(_p)
    {
        return "NPSB1;rev=0;SHARED_BANDITS_OFFER1"+this.signature(_p);
    },

    function canUse(_rt,_role,_p,_policy)
    {
        if (!this.available(_rt,_role) || _policy == null || !_policy.matchesSession(_rt) ||
            _p == null || _p.Seed != _policy.m.Seed || _p.Offer != _policy.m.Offer ||
            _p.Key != _policy.m.Key) return false;
        local sought=this.make(_p.Seed,_p.Offer,_p.Revision,_p.Nonce,_p.Objective,_policy);
        return sought != null && sought.Key == _p.Key;
    },

    function hostOffer(_rt,_p,_policy)
    {
        return this.canUse(_rt,"party_A",_p,_policy) ? this.proposalText(_p) : null;
    },

    // Caller obtains this string ONLY from the authenticated host stream.
    // Parsing is still exact and never records either acceptance.
    function readHostOffer(_rt,_wire,_policy)
    {
        if (!this.available(_rt,"party_B") || typeof _wire != "string" || _wire.len() > 252) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), coordinates=this.new("scripts/coop_world_sync");
        local f=c.pieces(_wire,59);
        if (f.len() != 8 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "SHARED_BANDITS_OFFER1" ||
            f[3] != "seed="+_rt.coopNativeSessionSeed() || f[4].find("rev=") != 0 ||
            f[5].find("offer=") != 0 || f[6].find("nonce=") != 0 || f[7].find("objective=") != 0)
            return null;
        local v=c.pieces(f[7].slice(10),44);
        if (v.len() != 6) return null;
        local o={Type=v[0],HX=coordinates.parseTileCoordinate(v[1]),HY=coordinates.parseTileCoordinate(v[2]),
            Kind=v[3],TX=coordinates.parseTileCoordinate(v[4]),TY=coordinates.parseTileCoordinate(v[5])};
        local p=this.make(f[3].slice(5),f[5].slice(6),f[4].slice(4),f[6].slice(6),o,_policy);
        return p != null && this.proposalText(p) == _wire ? p : null;
    },

    function voteText(_p,_yes)
    {
        // QV1 format is checked by the existing native guest ingress.
        // Revision/offer/nonce are allocated and bound to the exact host
        // proposal by the coordinator, not to an engine-local contract ID.
        return "QV1;seed="+_p.Seed+";rev="+_p.Revision+";offer="+_p.Offer+
            ";nonce="+_p.Nonce+";vote="+(_yes ? 1 : 0);
    },

    function guestChoice(_rt,_p,_policy,_clickedYes,_localOffer)
    {
        if (!this.canUse(_rt,"party_B",_p,_policy) || typeof _clickedYes != "bool") return null;
        if (_clickedYes)
        {
            if (_policy.acceptLocal(_rt,true,_localOffer) == null) return null;
        }
        else if (!_policy.declineBeforeAdmission(_rt)) return null;
        return this.voteText(_p,_clickedYes);
    },

    // Call only on the native authenticated guest ingress, never from chat
    // input or a role copied out of a payload. This does not accept for host.
    function hostReadChoice(_rt,_p,_policy,_wire)
    {
        if (!this.canUse(_rt,"party_A",_p,_policy) || typeof _wire != "string") return false;
        if (_wire == this.voteText(_p,false)) return _policy.declineBeforeAdmission(_rt);
        return _wire == this.voteText(_p,true) &&
            _policy.observePeerAccept(_rt,"party_B",_policy.acceptance("party_B"));
    },

    function decisionText(_p,_agreed)
    {
        return "NPSB1;rev=0;SHARED_BANDITS_DECISION1"+this.signature(_p)+";agreed="+(_agreed ? 1 : 0);
    },

    function hostDecision(_rt,_p,_policy)
    {
        if (!this.canUse(_rt,"party_A",_p,_policy)) return null;
        if (_policy.ready()) return this.decisionText(_p,true);
        return _policy.m.Declined ? this.decisionText(_p,false) : null;
    },

    // Caller obtains this string ONLY from the authenticated host stream.
    function guestReadDecision(_rt,_p,_policy,_wire)
    {
        if (!this.canUse(_rt,"party_B",_p,_policy) || typeof _wire != "string") return false;
        if (_wire == this.decisionText(_p,false)) return _policy.declineBeforeAdmission(_rt);
        return _wire == this.decisionText(_p,true) && _policy.m.LocalAccepted &&
            _policy.observePeerAccept(_rt,"party_A",_policy.acceptance("party_A"));
    }
};
