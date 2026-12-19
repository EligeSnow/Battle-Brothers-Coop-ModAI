// One paired, version-verified neutral invitation. The world owns dialogs,
// the host target re-check and launch; this object cannot start a scene.
this.coop_guest_neutral_exchange <- {
    m={Root=null,Role=null,Seed=null,LastSerial=0,Ticket=null},

    function configure(rt,paired)
    {
        if(this.m.Root!=null || rt==null || paired!=true) return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed();
        local codec=this.new("scripts/coop_encounter_snapshot");
        if((role!="party_A" && role!="party_B") || typeof seed!="string" ||
            seed=="0" || !codec.boundedDecimal(seed,"18446744073709551615")) return false;
        this.m.Root=rt;
        this.m.Role=role;
        this.m.Seed=seed;
        return true;
    },

    function available()
    {
        local r=this.m.Root;
        return r!=null && r.coopNativeLocalPartyId()==this.m.Role &&
            r.coopNativeSessionSeed()==this.m.Seed && r.coopNativePeerLink()=="LIVE" &&
            r.coopNativeWorldPhase()=="WORLD";
    },

    // Caller gives a locally checked field offer and the pair pinned by the
    // existing canonical RM2 exchange. Neither source comes from the vote.
    function stage(field,pair,catalog,now)
    {
        if(!this.available() || this.m.Ticket!=null || field==null || pair==null ||
            field.Seed!=this.m.Seed || typeof field.Serial!="integer" ||
            field.Serial<=this.m.LastSerial || field.Serial>999999999 ||
            field.RosterRevision!=pair.Revision) return false;
        local g=this.new("scripts/coop_guest_neutral_admission");
        if(!g.stage(field.Wire,this.m.Seed,field.Opponents,catalog,pair.A,pair.B,now)) return false;
        this.m.LastSerial=field.Serial;
        this.m.Ticket={Gate=g,Codec=this.new("scripts/coop_guest_neutral_consent_wire"),
            Serial=field.Serial,Offer=null,Outbound=null,Queued=null,Receipt=null,SaidYes=false};
        return true;
    },

    function current(pair,now)
    {
        local p=this.m.Ticket;
        if(p==null) return null;
        local g=p.Gate.pending(now);
        if(!this.available() || g==null || pair==null || pair.A!=g.A || pair.B!=g.B)
        {
            this.m.Ticket=null;
            return null;
        }
        return p;
    },

    // Only the actual host confirmation dialog calls this. The boolean
    // cannot be inferred from proximity or a transport ACK.
    function chooseHost(yes,pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_A" || typeof yes!="bool") return false;
        local t=p.Gate.m.Ticket;
        if(!p.Gate.answer("party_A",t.Wire,t.Opponents,pair.A,pair.B,yes,now)) return false;
        if(!yes){this.m.Ticket=null;return true;}
        p.Offer=p.Codec.offer(p.Gate,p.Serial,now);
        p.Outbound=p.Offer;
        return p.Offer!=null;
    },

    function receiveOffer(wire,pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_B" || p.Offer!=null ||
            !p.Codec.acceptsOffer(p.Gate,p.Serial,wire,now)) return false;
        local t=p.Gate.m.Ticket;
        if(!p.Gate.answer("party_A",t.Wire,t.Opponents,pair.A,pair.B,true,now)) return false;
        p.Offer=wire;
        return true;
    },

    function chooseGuest(yes,pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_B" || p.Offer==null || p.Outbound!=null ||
            p.Queued!=null || typeof yes!="bool") return false;
        p.Outbound=p.Codec.vote(p.Gate,p.Serial,p.Offer,yes,now);
        p.SaidYes=yes;
        return p.Outbound!=null;
    },

    function sent(p)
    {
        return p.Queued!=null && this.m.Root.coopNativeApplicationAcked("n")==p.Queued;
    },

    function flush(pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || p.Outbound==null || p.Queued!=null) return false;
        local reply=this.m.Root.coopNativePublishApplication("n|"+p.Outbound);
        if(typeof reply!="string" || reply.find("QUEUED:")!=0) return false;
        local n=reply.slice(7), codec=this.new("scripts/coop_encounter_snapshot");
        if(n=="0" || !codec.boundedDecimal(n,"18446744073709551615")) return false;
        p.Queued=n;
        return true;
    },

    function receiveVote(wire,pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_A" || p.Offer==null || !this.sent(p)) return false;
        local t=p.Gate.m.Ticket;
        return p.Codec.applyVote(p.Gate,p.Serial,wire,t.Opponents,pair.A,pair.B,now);
    },

    // Once the explicit response arrived via the application lane, pass
    // the same still-idle view to WQ1 and remember that pre-admission view.
    function guestIntent(reservation,pair,view,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_B" || p.Offer==null || !this.sent(p)) return false;
        if(!p.SaidYes){this.m.Ticket=null;return false;}
        local t=p.Gate.m.Ticket;
        if(t.Phase!="OFFERED") return false;
        if(!t.Guest && !p.Gate.answer("party_B",t.Wire,t.Opponents,pair.A,pair.B,true,now)) return false;
        if(!reservation.publish(this.m.Root,p.Gate,p.Serial,view,now,true)) return false;
        return p.Gate.expectGuest(view,now);
    },

    function prepareReceipt(pair,now)
    {
        local p=this.current(pair,now);
        if(p==null || this.m.Role!="party_A" || p.Receipt!=null) return false;
        local w=p.Codec.receipt(p.Gate,p.Serial,now);
        if(w==null) return false;
        p.Receipt=w;
        p.Outbound=w;
        p.Queued=null;
        return true;
    }
};