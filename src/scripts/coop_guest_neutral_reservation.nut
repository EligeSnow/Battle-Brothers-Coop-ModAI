// Adapter from an already-consented neutral offer to the native WQ1 inbox.
// One host world dispatcher must read WQ1. This object never drains that inbox,
// opens combat or changes factions. Location offers keep their existing nonce range.
this.coop_guest_neutral_reservation <- {
    m={Sent=null},

    function nonce(serial)
    {
        if(typeof serial!="integer" || serial<1 || serial>999999999) return null;
        return format("5%09d",serial);
    },

    function ready(gate,idleWire,now)
    {
        if(gate==null) return null;
        local t=gate.pending(now);
        local e=this.new("scripts/coop_encounter_snapshot").decode(idleWire);
        return t!=null && t.Phase=="OFFERED" && t.Host && t.Guest &&
            e!=null && e.A.Id=="0" && e.B.Id=="0" ? {Ticket=t,Revision=e.Revision}:null;
    },

    function build(gate,serial,idleWire,now)
    {
        local p=this.ready(gate,idleWire,now), n=this.nonce(serial);
        if(p==null || n==null) return null;
        local t=p.Ticket;
        return "WQ1;seed="+t.Seed+";rev="+p.Revision+";opponent="+t.Opponent+
            ";x="+t.X+";y="+t.Y+";join=0;nonce="+n;
    },

    // QA or version-aware live caller must explicitly own this dispatch context.
    function publish(rt,gate,serial,idleWire,now,paired)
    {
        if(!paired || rt==null || this.m.Sent!=null || rt.coopNativeLocalPartyId()!="party_B" ||
            rt.coopNativePeerLink()!="LIVE" || rt.coopNativeWorldPhase()!="WORLD") return false;
        local wire=this.build(gate,serial,idleWire,now);
        if(wire==null || rt.coopNativeSessionSeed()!=gate.m.Ticket.Seed ||
            rt.coopNativePublishWorldEncounter(wire)!="QUEUED") return false;
        this.m.Sent=wire;
        return true;
    },

    // True only for reserved neutral namespace; caller routes all other WQ1 to
    // the existing handlers and never passes neutral packets to the siege lobby.
    function owns(wire)
    {
        if(typeof wire!="string" || wire.len()>160) return false;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(wire,59);
        if(f.len()!=8 || f[0]!="WQ1" || f[7].find("nonce=")!=0) return false;
        local n=f[7].slice(6);
        return n.len()==10 && n[0]==53 && n!="5000000000" && c.boundedDecimal(n,"5999999999");
    },

    function dispatch(rt,gate,serial,wire,verifiedTarget,a,b,npc,now,paired)
    {
        if(!this.owns(wire)) return {Status="other",Wire=wire};
        if(!paired || rt==null || rt.coopNativeLocalPartyId()!="party_A" || rt.coopNativePeerLink()!="LIVE" ||
            rt.coopNativeWorldPhase()!="WORLD") return {Status="not-ready"};
        local view=rt.coopNativeEncounterSnapshot(), p=this.ready(gate,view,now), n=this.nonce(serial);
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(wire,59), t=p==null?null:p.Ticket;
        local cmp=this.new("scripts/coop_world_sync");
        if(t==null || n==null || rt.coopNativeSessionSeed()!=t.Seed || f[1]!="seed="+t.Seed ||
            f[2].find("rev=")!=0 || !c.boundedDecimal(f[2].slice(4),"18446744073709551615") ||
            f[2]=="rev=0" || cmp.compareDecimal(f[2].slice(4),p.Revision)>0 ||
            f[3]!="opponent="+t.Opponent || f[4]!="x="+t.X || f[5]!="y="+t.Y ||
            f[6]!="join=0" || f[7]!="nonce="+n)
        {
            rt.coopNativeDecideGuestWorldEncounter("dismiss|"+wire);
            return {Status="refused"};
        }
        if(gate.request(verifiedTarget,view,a,b,npc,now)==null)
        {
            rt.coopNativeDecideGuestWorldEncounter("dismiss|"+wire);
            return {Status="refused"};
        }
        local reply=rt.coopNativeDecideGuestWorldEncounter("together|"+wire);
        if(!gate.reserved(reply,now)) return {Status="native-refused"};
        return {Status="reserved",Encounter=gate.m.Ticket.Encounter};
    }
};
