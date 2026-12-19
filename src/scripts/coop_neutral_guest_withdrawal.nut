// Local controller for an all-survivor guest withdrawal. The caller must
// supply the receipt from the authenticated peer, not an ACK or a dialog.
// Does not remove world NPCs, settle victories, or read/write assets.
this.coop_neutral_guest_withdrawal <- {
    m={Ticket=null, Settlement=null, PeerMatched=false, Committed=false, Applied=false, ProofRevision=null, GuestReported=false, ReturnRevision=null},

    function prepare(rt,battle,opponent,rows,tactical,epoch=null)
    {
        if(this.m.Ticket!=null || rt==null || tactical==null || tactical.Entities.isCombatFinished() ||
            typeof rows!="array") return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed();
        if((role!="party_A" && role!="party_B") || rt.coopNativePeerLink()!="LIVE") return false;
        local c=this.new("scripts/coop_encounter_snapshot");
        local e=c.decode(rt.coopNativeEncounterSnapshot());
        if(!c.boundedDecimal(seed,"18446744073709551615") || seed=="0" ||
            e==null || battle=="0" || e.A.Id!=battle || e.B.Id!=battle ||
            (epoch!=null && (!c.boundedDecimal(epoch,"18446744073709551615") || epoch=="0")) ||
            e.A.Opponent!=opponent || e.B.Opponent!=opponent || e.A.Authority!="party_B" ||
            e.B.Authority!="party_B") return false;
        local liveHost=0;
        foreach(row in rows)
            if(row.Company=="party_A" && row.Actor!=null && row.Actor.isAlive() && row.Actor.isPlacedOnMap())
                ++liveHost;
        if(liveHost==0) return false;
        local settlement=this.new("scripts/coop_retreat_world_settlement");
        local proof=settlement.capture(rows,tactical.getRetreatRoster(),"party_B",battle);
        if(proof==null) return false;
        this.m.Settlement=settlement;
        this.m.Ticket={Role=role,Seed=seed,Battle=battle,Opponent=opponent,Revision=e.Revision,Report=proof,Epoch=epoch};
        return true;
    },

    function available(rt)
    {
        local t=this.m.Ticket;
        return rt!=null && t!=null && rt.coopNativeLocalPartyId()==t.Role &&
            rt.coopNativeSessionSeed()==t.Seed && rt.coopNativePeerLink()=="LIVE";
    },

    function matchPeer(rt,sender,receipt)
    {
        if(!this.available(rt) || this.m.PeerMatched) return false;
        local t=this.m.Ticket;
        if(sender!=(t.Role=="party_A"?"party_B":"party_A") || receipt!=t.Report.Proof) return false;
        this.m.PeerMatched=true;
        return true;
    },

    function commitHost(rt)
    {
        if(!this.available(rt) || !this.m.PeerMatched || this.m.Committed ||
            this.m.Ticket.Role!="party_A") return false;
        local t=this.m.Ticket, e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(e==null || e.A.Id!=t.Battle || e.B.Id!=t.Battle || e.A.Opponent!=t.Opponent ||
            e.B.Opponent!=t.Opponent || e.A.Authority!="party_B" || e.B.Authority!="party_B" ||
            rt.coopNativeWithdrawVerifiedGuestCompany(t.Battle)!="ACK") return false;
        this.m.Committed=true;
        return true;
    },

    function splitVerified(rt)
    {
        if(!this.available(rt) || !this.m.PeerMatched) return false;
        local t=this.m.Ticket, e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        return e!=null && this.new("scripts/coop_world_sync").compareDecimal(e.Revision,t.Revision)>0 &&
            e.A.Id==t.Battle && e.A.Opponent==t.Opponent && e.A.Authority=="party_A" && e.B.Id=="0";
    },

    // The full host witness is compared locally on B. Only then does B send
    // a battle/epoch-bound result receipt over the authenticated guest lane.
    // The reserved nonce is distinct from scoped order/AI acknowledgement.
    function exchange(rt)
    {
        if(!this.available(rt) || this.m.Ticket.Epoch==null) return false;
        local t=this.m.Ticket;
        local doc="NPSB1;rev=0;TACTICAL_RETREAT_SETTLEMENT1;seed="+t.Seed+";epoch="+t.Epoch+";"+t.Report.Proof;
        local ack="TA1;seed="+t.Seed+";battle="+t.Battle+";epoch="+t.Epoch+
            ";company=party_B;slot=1;nonce=16383;kind=result-receipt;result=3;survivors="+t.Report.Rows.len();
        if(t.Role=="party_A")
        {
            if(this.m.Committed) return this.splitVerified(rt);
            if(this.m.ProofRevision==null)
            {
                local status=rt.coopNativePublishNpcEntityStream(doc);
                if(status.find("QUEUED:")==0) this.m.ProofRevision=status.slice(7);
                return false;
            }
            if(rt.coopNativeNpcEntityStreamAckedRevision()!=this.m.ProofRevision) return false;
            if(!this.m.PeerMatched)
            {
                local reply=rt.coopNativeTakeGuestTactical();
                if(reply=="UNAVAILABLE") return false;
                if(reply!=ack || !this.matchPeer(rt,"party_B",t.Report.Proof))
                    throw "neutral-withdrawal-guest-receipt-differs";
            }
            return this.commitHost(rt) && this.splitVerified(rt);
        }
        if(!this.m.PeerMatched)
        {
            local received=rt.coopNativeNextNpcEntityStream();
            if(received=="UNAVAILABLE") return false;
            if(received!=doc || !this.matchPeer(rt,"party_A",t.Report.Proof))
                throw "neutral-withdrawal-host-witness-differs";
        }
        if(!this.m.GuestReported)
            this.m.GuestReported=rt.coopNativePublishGuestTactical(ack)=="QUEUED";
        if(!this.m.GuestReported || !this.splitVerified(rt)) return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        // Pin only the split actually observed by the withdrawing guest,
        // before unloading tactical state. A later empty view cannot arm it.
        if(this.m.ReturnRevision==null && e!=null && e.A.Id==t.Battle && e.A.Opponent==t.Opponent &&
            e.A.Authority=="party_A" && e.B.Id=="0" &&
            this.new("scripts/coop_world_sync").compareDecimal(e.Revision,t.Revision)>0)
            this.m.ReturnRevision=e.Revision;
        return this.m.ReturnRevision!=null;
    },

    function nextRevision(seq)
    {
        if(seq=="18446744073709551615") return null;
        local digits="0123456789", tail="";
        for(local i=seq.len()-1;i>=0;--i)
        {
            if(seq[i]<57)
            {
                local n=seq[i]-47;
                return seq.slice(0,i)+digits.slice(n,n+1)+tail;
            }
            tail+="0";
        }
        return "1"+tail;
    },

    function guestReturnVerified(rt)
    {
        if(!this.available(rt) || !this.m.PeerMatched || this.m.Ticket.Role!="party_B") return false;
        if(this.splitVerified(rt)) return true;
        if(!this.m.GuestReported || this.m.ReturnRevision==null) return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        // Only the immediate following revision may close the host's scope
        // while the guest loads the world. Never admit a newly active fight.
        return e!=null && e.A.Id=="0" && e.B.Id=="0" &&
            e.Revision==this.nextRevision(this.m.ReturnRevision);
    },

    function applyGuest(rt,roster)
    {
        if(this.m.Applied || !this.guestReturnVerified(rt)) return null;
        local t=this.m.Ticket, r=this.m.Settlement.applyOwn(t.Report,t.Report.Proof,t.Role,t.Battle,roster);
        if(r!=null) this.m.Applied=true;
        return r;
    }
};