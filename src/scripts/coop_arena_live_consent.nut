// Standard-arena consent over one caller-leased authenticated message lane.
// No encounter launch, stock contract mutation, award or automatic input.
this.coop_arena_live_consent <- {
    m={ C=null, Gate=null, Status="OFF", Offer=null, Scope=null, Since=null, Pending=null,
        Offered=false, Presented=false, Choice=null, LastAck="0", Refusal=null },

    function configure(_c)
    {
        if(this.m.Status!="OFF" || typeof _c!="table") return false;
        foreach(k in ["Role","Seed","Town","GateFactory","CurrentTown","SessionLive","Now",
                       "OwnContract","LocalSlots","GuestProof","AllowIncoming","Fresh","Publish","Ack","Take"])
            if(!(k in _c)) return false;
        foreach(k in ["GateFactory","CurrentTown","SessionLive","Now","OwnContract","LocalSlots","GuestProof",
                       "AllowIncoming","Fresh","Publish","Ack","Take"])
            if(typeof _c[k]!="function") return false;
        if(_c.Role!="party_A" && _c.Role!="party_B") return false;
        local gate=_c.GateFactory();
        if(gate==null || !gate.uint(_c.Seed,"18446744073709551615") || !gate.uint(_c.Town,"2147483647"))
            return false;
        this.m.C=clone _c; this.m.Gate=gate; this.m.Status="IDLE";
        return true;
    },

    function gte(_a,_b)
    {
        return _a.len()>_b.len() || (_a.len()==_b.len() && _a>=_b);
    },

    function freeze(_why)
    {
        this.m.Status="FROZEN";this.m.Refusal=_why;
        return false;
    },

    function context()
    {
        local c=this.m.C;
        try {return c!=null && c.SessionLive(c.Role,c.Seed)==true && c.CurrentTown()==c.Town;}
        catch(_) {return false;}
    },

    function active()
    {
        if(!this.context()) return this.freeze("link-or-town");
        local now=this.m.C.Now();
        if((typeof now!="float" && typeof now!="integer") || !(now>=0.0) ||
            (this.m.Since!=null && (now<this.m.Since || now-this.m.Since>30.0)))
            return this.freeze("expired");
        return true;
    },

    function setGate(_hostContract,_nonce)
    {
        local c=this.m.C, self=this, scope={Seed=c.Seed,Town=c.Town,HostContract=_hostContract,Nonce=_nonce};
        local owner=function(t,_id){
            return c.Role=="party_A" && t==c.Town && _id==_hostContract && c.OwnContract(t,_id)==true;
        };
        if(!this.m.Gate.configure({
            Role=c.Role,Seed=c.Seed,Town=c.Town,Contract=_hostContract,Now=c.Now,
            Live=function(){return self.context();},Owner=owner,
            LocalSlots=c.LocalSlots,GuestProof=c.GuestProof
        })) return false;
        this.m.Scope=scope;
        return true;
    },

    function enqueue(_doc)
    {
        if(this.m.Pending!=null || typeof _doc!="string" || _doc.len()<1 || _doc.len()>150)
            return this.freeze("outbound-overflow");
        this.m.Pending={Body=_doc,Revision=null};
        return true;
    },

    // Called only by the actual local host's regular Arena Start control.
    // Success queues an invitation, not native combat.
    function hostStart(_hostContract,_nonce,_hostSlots)
    {
        local c=this.m.C,g=this.m.Gate;
        if(c==null || c.Role!="party_A" || this.m.Status!="IDLE" ||
           !g.uint(_hostContract,"2147483647") || !g.uint(_nonce,"2147483647")) return false;
        try
        {
            if(!this.active() || c.OwnContract(c.Town,_hostContract)!=true || g.slots(_hostSlots,2)==null ||
               c.LocalSlots(clone _hostSlots)!=true) return false;
            if(!this.setGate(_hostContract,_nonce)) return this.freeze("gate");
            local message=g.invite(_nonce,_hostSlots);
            if(message==null || c.Fresh(clone this.m.Scope,c.Role)!=true) return this.freeze("stale-or-invalid-offer");
            this.m.Since=c.Now();this.m.Offer=message;this.m.Status="INVITING";
            return this.enqueue(message);
        }
        catch(_) {return this.freeze("host-exception");}
    },

    function incomingOffer(_body)
    {
        local c=this.m.C,g=this.m.Gate;
        if(typeof _body!="string" || _body.len()>125) return this.freeze("offer-format");
        local a=g.split(_body,59);
        if(a.len()!=6 || a[0]!="ARO1" || a[1]!="seed="+c.Seed || a[2]!="town="+c.Town ||
            a[3].find("contract=")!=0 || a[4].find("offer=")!=0 || a[5].find("host=")!=0)
            return this.freeze("offer-scope");
        local hostContract=a[3].slice(9), nonce=a[4].slice(6);
        if(!g.uint(hostContract,"2147483647") || !g.uint(nonce,"2147483647") ||
           g.decodeSlots(a[5].slice(5),2)==null)
            return this.freeze("offer-format");
        // HostContract is an opaque invitation identity at B. There is NO
        // comparison against a guest contract. Verify the actual local town
        // and eligible Standard Arena entrance via AllowIncoming.
        if(c.AllowIncoming(c.Town,hostContract,nonce)!=true || !this.setGate(hostContract,nonce) ||
           !g.seeInvite("party_A",_body) || c.Fresh(clone this.m.Scope,c.Role)!=true)
            return this.freeze("stale-or-ineligible-offer");
        this.m.Since=c.Now();this.m.Offer=_body;this.m.Status="INVITED";
        return true;
    },

    function guestInvite()
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_B" || this.m.Status!="INVITED") return null;
        try {if(!this.active()) return null;}
        catch(_) {this.freeze("presentation");return null;}
        return {Offer=this.m.Offer,Scope=clone this.m.Scope,HostSlots=clone this.m.Gate.m.Offer.Host};
    },

    // Call only from the actual invitation UI's shown callback; this
    // acknowledgment is NOT consent and sends nothing.
    function guestPresented(_offer)
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_B" || this.m.Status!="INVITED" ||
           this.m.Presented || _offer!=this.m.Offer) return false;
        try
        {
            if(!this.active()) return false;
            this.m.Presented=true;
            return true;
        }
        catch(_) {return this.freeze("presentation");}
    },

    // An explicit player action distinct from receiving/seeing the invite.
    function guestVote(_offer,_accept,_slots)
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_B" || this.m.Status!="INVITED" || !this.m.Presented ||
           _offer!=this.m.Offer || typeof _accept!="bool") return false;
        try
        {
            if(!this.active()) return false;
            local message=this.m.Gate.vote(_accept,_slots);
            if(message==null)
                return this.m.Gate.m.Status=="BLOCKED" ? this.freeze("guest-roster-or-timeout") : false;
            this.m.Choice=_accept;this.m.Status="VOTING";
            return this.enqueue(message);
        }
        catch(_) {return this.freeze("guest-exception");}
    },

    function pump()
    {
        local c=this.m.C,p=this.m.Pending,g=this.m.Gate;
        if(p==null) return true;
        if(p.Revision==null)
        {
            // Callback result is BUSY (no application accepted yet),
            // QUEUED:<canonical revision>, or a terminal failure.
            local answer=c.Publish(p.Body);
            if(answer=="BUSY") return true;
            if(typeof answer!="string" || answer.find("QUEUED:")!=0)
                return this.freeze("publish");
            local seq=answer.slice(7);
            if(!g.uint(seq,"18446744073709551615") || this.gte(this.m.LastAck,seq))
                return this.freeze("publish-revision");
            p.Revision=seq;
            return true;
        }
        local ack=c.Ack();
        if(ack!="0" && !g.uint(ack,"18446744073709551615")) return this.freeze("ack-revision");
        if(ack!=p.Revision) return this.gte(ack,p.Revision) ? this.freeze("ack-ahead") : true;
        this.m.LastAck=ack; this.m.Pending=null;
        if(c.Role=="party_A") {this.m.Offered=true;this.m.Status="INVITED";}
        else this.m.Status=this.m.Choice ? "ACCEPTED" : "DECLINED";
        return true;
    },

    function tick()
    {
        local c=this.m.C, status=this.m.Status;
        if(c==null || status=="OFF" || status=="FROZEN" || status=="USED" ||
           status=="ACCEPTED" || status=="DECLINED") return status;
        try
        {
            if(!this.active() || !this.pump()) return this.m.Status;
            if((c.Role=="party_A" && this.m.Offered && this.m.Status=="INVITED") ||
               (c.Role=="party_B" && this.m.Status=="IDLE"))
            {
                // nil means empty. The outer caller, not the document,
                // authenticates the single remote sender role.
                local p=c.Take();
                if(p==null) return this.m.Status;
                if(typeof p!="table" || !("Role" in p) || !("Body" in p) ||
                   p.Role!=(c.Role=="party_A" ? "party_B" : "party_A"))
                    {this.freeze("sender");return this.m.Status;}
                if(c.Role=="party_B") this.incomingOffer(p.Body);
                else
                {
                    if(!this.m.Gate.seeVote(p.Role,p.Body)) this.freeze("decision");
                    else this.m.Status=this.m.Gate.m.Status=="DECLINED" ? "DECLINED" : "READY";
                }
            }
            return this.m.Status;
        }
        catch(_) {this.freeze("transport-exception");return this.m.Status;}
    },

    function takeHostConsent()
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_A" || this.m.Status!="READY" || !this.m.Offered)
            return null;
        try
        {
            if(!this.active()) return null;
            local approval=this.m.Gate.takeHostConsent();
            if(approval==null) {this.freeze("native-consent-no-longer-valid");return null;}
            this.m.Status="USED";
            return approval;
        }
        catch(_) {this.freeze("consent-exception");return null;}
    }
};
