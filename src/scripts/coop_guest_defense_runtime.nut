// Ownership of the defense metadata lane. The campaign owns ticking this
// controller, providing its current W1 projection and the exact published RM2.
// Nothing here opens a tactical battle.
this.coop_guest_defense_runtime <- {
    m={RT=null, Role=null, Seed=null, Model=null, Sync=null, Paused=true, At=null,
       LastSent=null, SentAt=null, Pulse=0, Bound=false, Contact=null, HostOffer=null, Serial=0,
       GuestWire=null, GuestOffer=null, GuestFloor=0},

    function configure(rt)
    {
        if(this.m.RT!=null || rt==null) return false;
        foreach(k in ["coopNativeLocalPartyId","coopNativeSessionSeed","coopNativePeerLink","coopNativeWorldPhase",
            "coopNativeArmApplicationLane","coopNativePublishApplication","coopNativeTakeApplication"])
            if(!(k in rt) || typeof rt[k]!="function") return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed(),
              c=this.new("scripts/coop_encounter_snapshot");
        if((role!="party_A" && role!="party_B") || typeof seed!="string" ||
            seed=="0" || !c.boundedDecimal(seed,"18446744073709551615")) return false;
        this.m.RT=rt;
        this.m.Role=role;
        this.m.Seed=seed;
        this.m.Model=this.new("scripts/coop_guest_defense_projection");
        return true;
    },

    function available()
    {
        local r=this.m.RT;
        return r!=null && r.coopNativeSessionSeed()==this.m.Seed &&
            r.coopNativeLocalPartyId()==this.m.Role && r.coopNativePeerLink()=="LIVE" &&
            r.coopNativeWorldPhase()=="WORLD";
    },

    function tick(sync,ownPublished,assets,player,paused,now)
    {
        local m=this.m, r=m.RT;
        if(!this.available() || !m.Model.timing(now) || typeof paused!="bool" ||
            (m.At!=null && now<m.At))
        {
            m.Paused=true;
            m.Contact=null;
            return false;
        }
        m.Sync=sync;
        m.Paused=paused;
        m.At=now;
        if(r.coopNativeArmApplicationLane("BB-COOP-APPLICATION-LANE-1")!="READY") return false;
        if(m.Role=="party_A")
        {
            local text=r.coopNativeTakeApplication("d");
            if(text=="UNAVAILABLE") return true;
            if(typeof text=="string" && text.find("GR1;")==0)
            {
                local h=m.HostOffer;
                if(h==null || h.Sent==null || h.Ack || now-h.At>6.0 ||
                    text!=this.new("scripts/coop_guest_defense_offer").receipt(h.Field)) return false;
                h.Ack=true;
                return true;
            }
            return m.Model.accept(r,sync,text,now);
        }
        if(!paused && m.GuestWire==null && m.GuestOffer==null)
        {
            local text=r.coopNativeTakeApplication("d");
            if(typeof text=="string" && text.find("GF1;")==0) m.GuestWire={Text=text,At=now};
        }
        if(paused || (m.SentAt!=null && now-m.SentAt<0.7)) return true;
        if(m.Pulse>=999999999) return false;
        local doc=m.Model.guestDocument(r,sync,ownPublished,assets,player,m.Pulse+1);
        if(doc==null || doc==m.LastSent) return false;
        local reply=r.coopNativePublishApplication("d|"+doc);
        if(typeof reply!="string" || reply.find("QUEUED:")!=0) return false;
        m.LastSent=doc; ++m.Pulse;
        m.SentAt=now;
        return true;
    },

    // Caller gives the native real-time clock at installation, so pending
    // projections expire even when the campaign's tick has been suspended.
    function bindAI(now)
    {
        local m=this.m, r=m.RT, self=this;
        if(m.Bound || m.Role!="party_A" || !this.available() || typeof now!="function" ||
            "CoopGuestDefenseProjection" in r || "CoopGuestDefenseContact" in r) return false;
        r.CoopGuestDefenseProjection<-function(){return self.projection(now());};
        r.CoopGuestDefenseContact<-function(proof){return self.record(proof,now());};
        m.Bound=true;
        return true;
    },

    function projection(now)
    {
        local m=this.m;
        if(!m.Bound || !this.available() || m.Sync==null || m.At==null ||
            !m.Model.timing(now) || now<m.At || now-m.At>0.5) return null;
        return m.Model.current(m.RT,m.Sync,m.Paused,now);
    },

    function record(proof,now)
    {
        local m=this.m, p=this.projection(now);
        if(p==null || typeof proof!="table" || m.Contact!=null ||
            m.HostOffer!=null || proof.Role!="party_B" || proof.Seed!=p.Seed || proof.Seq!=p.Seq ||
            proof.Marker!=p.Marker || proof.GuestX!=p.X || proof.GuestY!=p.Y || proof.Enemy==null) return false;
        m.Contact={Proof=proof,At=now};
        return true;
    },

    // Host keeps the exact stock-selected enemy while the guest prepares
    // the local entry. The authenticated echo precedes native assignment.
    function advanceHost(world,catalog,night,now)
    {
        local m=this.m, r=m.RT;
        if(m.Role!="party_A" || !this.available() || !m.Model.timing(now) || m.Paused ||
            typeof catalog!="table" || typeof night!="bool" || world==null ||
            !("coopNativeAdmitVerifiedGuestDefense" in r)) return null;
        local h=m.HostOffer, p=this.projection(now);
        if(h==null)
        {
            if(p==null) return null;
            local q=this.take(now), roster=m.Model.roster(r), tile=p.Marker.getTile();
            if(q==null || roster==null || tile==null || m.Serial>=999999999) return null;
            local policy=this.new("scripts/coop_guest_defense_target");
            if(policy.onSelectedContact(r,world,q.Enemy,p.Marker,p)==null) return null;
            local troops=this.new("scripts/coop_hostile_world_contact").roster(q.Enemy,catalog);
            if(troops==null) return null;
            local d={Seed=p.Seed, Serial=m.Serial+1, RosterRevision=roster.revision, World=p.Seq,
                Opponent=q.EnemyId,X=p.X,Y=p.Y,Terrain=tile.TacticalType,Night=night,Opponents=troops,
                Defending="party_B"};
            local body=this.new("scripts/coop_guest_defense_offer").build(d,catalog);
            if(body==null) return null;
            ++m.Serial;
            h={At=now, Enemy=q.Enemy, Field=d, Body=body, Sent=null, Ack=false};
            m.HostOffer=h;
        }
        if(h.At>now || now-h.At>6.0 || p==null || p.X!=h.Field.X || p.Y!=h.Field.Y)
        {m.HostOffer=null;return null;}
        if(h.Sent==null)
        {
            local sent=r.coopNativePublishApplication("d|"+h.Body);
            if(typeof sent=="string" && sent.find("QUEUED:")==0) h.Sent=sent.slice(7);
            return null;
        }
        if(!h.Ack) return null;
        m.HostOffer=null;
        local policy=this.new("scripts/coop_guest_defense_target"), roster=m.Model.roster(r);
        local contact=policy.onSelectedContact(r,world,h.Enemy,p.Marker,p);
        if(contact==null || contact.EnemyId!=h.Field.Opponent || roster==null || roster.revision!=h.Field.RosterRevision ||
            night!=h.Field.Night || this.new("scripts/coop_hostile_world_contact").roster(h.Enemy,catalog)!=h.Field.Opponents)
            return null;
        local reply=r.coopNativeAdmitVerifiedGuestDefense(contact.EnemyId+"|"+p.Seq+"|"+p.X+"|"+p.Y);
        local c=this.new("scripts/coop_encounter_snapshot");
        if(typeof reply!="string" || reply.find("ADMITTED:")!=0 ||
            !c.boundedDecimal(reply.slice(9),"18446744073709551615") || reply.slice(9)=="0") return null;
        return {Encounter=reply.slice(9),Field=h.Field,Enemy=h.Enemy};
    },

    // Guest validates against its own current map/roster before echoing.
    // The local caller must prepare its UI and projection before passing true.
    function advanceGuest(tile,own,catalog,ready,now)
    {
        local m=this.m, r=m.RT;
        if(m.Role!="party_B" || r==null || !m.Model.timing(now) || m.Paused || !this.available()) return null;
        local q=m.GuestOffer, w=m.GuestWire, o=this.new("scripts/coop_guest_defense_offer");
        if(q==null && w!=null)
        {
            m.GuestWire=null;
            if(now<w.At || now-w.At>5.0) return null;
            local d=o.resolve(w.Text,m.Seed,tile,own,catalog);
            if(d==null || d.Serial<=m.GuestFloor) return null;
            m.GuestFloor=d.Serial;
            q={At=w.At,Wire=w.Text,Field=d,Echoed=false};
            m.GuestOffer=q;
        }
        if(q==null) return null;
        if(now<q.At || now-q.At>8.0 || o.resolve(q.Wire,m.Seed,tile,own,catalog)==null)
        {m.GuestOffer=null;return null;}
        if(ready!=true) return {Field=q.Field,Admission=null};
        if(!q.Echoed)
        {
            local send=r.coopNativePublishApplication("d|"+o.receipt(q.Field));
            q.Echoed=typeof send=="string" && send.find("QUEUED:")==0;
            return null;
        }
        local c=this.new("scripts/coop_encounter_snapshot");
        local admission=o.assignment(c.decode(r.coopNativeEncounterSnapshot()),q.Field);
        if(admission==null) return null;
        m.GuestOffer=null;
        return {Field=q.Field,Admission=admission};
    },

    // Only the authoritative campaign caller may consume this and then
    // revalidate both entities at the actual native battle reservation seam.
    function take(now)
    {
        local m=this.m, q=m.Contact;
        m.Contact=null;
        if(q==null || !m.Model.timing(now) || now<q.At || now-q.At>1.0) return null;
        local p=this.projection(now);
        if(p==null || q.Proof.Marker!=p.Marker || q.Proof.Seed!=p.Seed ||
            q.Proof.GuestX!=p.X || q.Proof.GuestY!=p.Y) return null;
        return q.Proof;
    }
};
