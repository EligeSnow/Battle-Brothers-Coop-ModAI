// Shared trophies post-victory coordinator. The caller supplies authenticated
// command and host-publication endpoints. No stash mutations in this phase.
this.coop_item_claim_phase <- {
    m={ C=null, Status="OFF", Stage={}, Pending={}, Left={party_A=false,party_B=false},
        GuestDone=false, HostSeen=false, LeaveNonce=0, PlansExposed=false },

    function arm(_marker,_victory,_cfg)
    {
        return _marker=="BB-COOP-ITEM-CLAIM-PHASE-QA-1" && this.armProduction(_victory,_cfg);
    },

    function armProduction(_victory,_cfg)
    {
        if(this.m.Status!="OFF" ||
           _victory==null || !_victory.m.Closed || _victory.m.Result==null ||
           _victory.m.Ctx==null || _victory.m.Ctx.Role!=_cfg.Role ||
           _victory.m.Ctx.Encounter!=_cfg.Battle || _victory.m.Ctx.Opponent!=_cfg.Site ||
           !_cfg.Wire.key(_cfg.Seed,_cfg.Battle,_cfg.Site) ||
           (_cfg.Role!="party_A" && _cfg.Role!="party_B") || _cfg.Ui==null ||
           (_cfg.Role=="party_A")!=(_cfg.Ledger!=null) || _cfg.Capacity==null || _cfg.Stage==null ||
           _cfg.Emit==null || _cfg.Publish==null || _cfg.Refresh==null) return false;
        local k=_cfg.Seed+":"+_cfg.Battle+":"+_cfg.Site;
        if(_cfg.Ui.m.Board!=k || !_cfg.Ui.m.Open || _cfg.Ui.m.Closed ||
           (_cfg.Ledger!=null && _cfg.Ledger.m.Board!=k)) return false;
        this.m.C=_cfg; this.m.Status="OPEN";
        return true;
    },

    function freeze()
    {
        this.m.Status="FROZEN"; return false;
    },

    // Use this only as the native screen's send callback.
    function pick(_req)
    {
        local c=this.m.C;
        if(this.m.Status!="OPEN" || c==null || c.Ui.m.Closed || _req.Board!=c.Ui.m.Board ||
            _req.Role!=c.Role || _req.Nonce>=65) return false;
        return this.send(c.Wire.encode(c.Seed,c.Battle,c.Site,c.Role,_req.Nonce,_req.Serial,"pick"));
    },

    function send(_cmd)
    {
        if(_cmd==null) return this.freeze();
        local c=this.m.C;
        try {
            if(c.Role=="party_A") return this.hostCommand("party_A",_cmd);
            return c.Emit(_cmd)==true || this.freeze();
        } catch(_) { return this.freeze(); }
    },

    // Local owner makes an exact isolated prepared object and reserves a stash
    // slot in the supplied adapter; Stage must never actually write that stash.
    // Unknown outcomes are never transmitted as 'no_write'.
    function ownerGrant(_grant)
    {
        local c=this.m.C, p=c.Ui.m.Pending;
        if(this.m.Status!="OPEN" || p==null || typeof _grant!="table" ||
            _grant.Code!="GRANTED" || _grant.Board!=p.Board || _grant.Role!=c.Role ||
            _grant.Serial!=p.Serial || _grant.Nonce!=p.Nonce ||
            _grant.Token!=p.Board+":"+p.Role+":"+p.Serial+":"+p.Nonce) return this.freeze();
        local token=_grant.Token;
        if(!(token in this.m.Stage))
        {
            local r=null;
            try { r=c.Stage(clone _grant); } catch(_) { return this.freeze(); }
            if(r==null || (r.Code!="COMMITTED" && r.Code!="VERIFIED_NO_WRITE") ||
                (r.Code=="COMMITTED" && (!("Plan" in r) || r.Plan==null))) return this.freeze();
            this.m.Stage[token] <- r;
        }
        local r=this.m.Stage[token], code=r.Code=="COMMITTED" ? "committed" : "no_write";
        return this.send(c.Wire.encode(c.Seed,c.Battle,c.Site,c.Role,_grant.Nonce,_grant.Serial,code));
    },

    // Invoke only on host with the externally authenticated sender role.
    function hostCommand(_authenticatedRole,_doc)
    {
        local c=this.m.C;
        if(this.m.Status!="OPEN" || c.Role!="party_A") return false;
        local x=c.Wire.decode(_doc,c.Seed,c.Battle,c.Site,_authenticatedRole);
        if(x==null) return this.freeze();
        local role=x.Role;
        if(x.Action=="leave")
        {
            if(x.Nonce!=65 || role in this.m.Pending) return this.freeze();
            if(this.m.Left[role]) return true;
            this.m.Left[role]=true;
            return this.publish();
        }
        if(this.m.Left[role] || x.Nonce>=65) return this.freeze();
        if(x.Action=="pick")
        {
            if(role in this.m.Pending) return this.freeze();
            local capacity=c.Capacity(role,x.Serial);
            if(typeof capacity!="bool") return this.freeze();
            local ack=c.Ledger.pick(x.Board,role,x.Serial,x.Nonce,capacity);
            if(ack==null) return this.freeze();
            if(ack.Code!="GRANTED") return this.publish(null,ack);
            this.m.Pending[role] <- ack;
            return this.publish(ack,null);
        }
        if(!(role in this.m.Pending)) return this.freeze();
        local ack=this.m.Pending[role];
        if(ack.Serial!=x.Serial || ack.Nonce!=x.Nonce) return this.freeze();
        local code=x.Action=="committed" ? "COMMITTED" : "VERIFIED_NO_WRITE";
        local settled=c.Ledger.confirm(x.Board,role,x.Nonce,ack.Token,code);
        if(settled==null) return this.freeze();
        delete this.m.Pending[role];
        return this.publish(null,{Board=x.Board,Role=role,Nonce=x.Nonce,Serial=x.Serial,
            Code=code,Token=ack.Token,Revision=settled.Revision});
    },

    function publish(_grant=null,_final=null)
    {
        local c=this.m.C, view=c.Ledger.snapshot();
        if(view==null) return this.freeze();
        local both=this.m.Left.party_A && this.m.Left.party_B && this.m.Pending.len()==0;
        // Publication must be ordered and accepted by the channel before the
        // host starts the local handler (which may synchronously settle).
        local packet={View=view,Grant=_grant!=null && _grant.Role=="party_B" ? clone _grant : null,
            Final=_final!=null && _final.Role=="party_B" ? clone _final : null, Both=both};
        if(c.Publish(packet)!=true) return this.freeze();
        c.Refresh(view,_final!=null && _final.Role=="party_A" ? _final : null);
        if(_final!=null && _final.Role=="party_A" && c.Ui.m.Pending!=null) return this.freeze();
        if(both) this.m.HostSeen=true;
        return _grant==null || _grant.Role!="party_A" || this.ownerGrant(_grant);
    },

    // Host-only publications must come from the externally authenticated peer.
    function guestUpdate(_authenticatedRole,_packet)
    {
        local c=this.m.C;
        if(this.m.Status!="OPEN" || c.Role!="party_B" || _authenticatedRole!="party_A" ||
            typeof _packet!="table") return this.freeze();
        foreach(k in ["View","Grant","Final","Both"]) if(!(k in _packet)) return this.freeze();
        if(typeof _packet.View!="table" || !("Board" in _packet.View) ||
            _packet.View.Board!=c.Ui.m.Board || typeof _packet.Both!="bool" ||
            (_packet.Grant!=null && (_packet.Final!=null || _packet.Both))) return this.freeze();
        c.Refresh(_packet.View,_packet.Final);
        if(_packet.Final!=null && c.Ui.m.Pending!=null) return this.freeze();
        if(_packet.Both)
        {
            if(!this.m.Left.party_B || c.Ui.m.Pending!=null) return this.freeze();
            this.m.GuestDone=true;
        }
        return _packet.Grant==null || this.ownerGrant(_packet.Grant);
    },

    // Native Leave invokes this after the adapter locks the UI.
    function leave()
    {
        local c=this.m.C;
        if(this.m.Status!="OPEN" || !c.Ui.m.Closed || c.Ui.m.Pending!=null || this.m.LeaveNonce!=0)
            return false;
        this.m.LeaveNonce=65;
        if(c.Role=="party_B") this.m.Left.party_B=true;
        return this.send(c.Wire.encode(c.Seed,c.Battle,c.Site,c.Role,65,0,"leave"));
    },

    // Pass to the caller's checked world settlement exactly once. Merely
    // receiving these plans does not permit direct stash mutation or a save.
    function takePlans(_linkLive,_bothDeliveryAck=false)
    {
        if(this.m.PlansExposed || !this.canExit(_linkLive,_bothDeliveryAck)) return null;
        local rows=[];
        foreach(token,e in this.m.Stage)
            if(e.Code=="COMMITTED") rows.push({Token=token,Plan=e.Plan});
        this.m.PlansExposed=true;
        return rows;
    }
    // Host delivery acknowledgement must be at least the exact ordered
    // publication that carried Both=true; false (timeout/missing) freezes exit.
    function canExit(_linkLive,_bothDeliveryAck=false)
    {
        if(!_linkLive || this.m.Status!="OPEN" || this.m.C.Ui.m.Pending!=null) return false;
        return this.m.C.Role=="party_A" ? this.m.HostSeen && _bothDeliveryAck : this.m.GuestDone;
    }
};
