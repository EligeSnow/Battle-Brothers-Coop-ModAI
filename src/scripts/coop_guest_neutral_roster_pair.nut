// One neutral offer's RM2 exchange over the existing roster streams.
// Only a version-aware idle world caller may stage an offer. The caller must
// allocate a fresh shared revision newer than either stream, and must not run
// this beside another roster producer (bootstrap and location lobby).
this.coop_guest_neutral_roster_pair <- {
    m={Ticket=null},

    function scope(rt,role,seed)
    {
        if(rt==null || (role!="party_A" && role!="party_B") || rt.coopNativeLocalPartyId()!=role ||
            rt.coopNativeSessionSeed()!=seed || rt.coopNativePeerLink()!="LIVE" ||
            rt.coopNativeWorldPhase()!="WORLD") return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        return e!=null && e.A.Id=="0" && e.B.Id=="0";
    },

    function validated(codec,wire,role,seed,rev)
    {
        if(typeof wire!="string" || wire.find("RM2|")!=0) return null;
        local r=codec.parseReport(wire,role,seed);
        return r!=null && r.revision==rev && r.brothers.len()>0 && r.brothers.len()<=12 ? r:null;
    },

    function stage(rt,role,seed,rev,own,paired,now)
    {
        if(this.m.Ticket!=null || paired!=true || !this.scope(rt,role,seed) ||
            (typeof now!="integer" && typeof now!="float") || !(now>=0 && now<1.0e12))
            return false;
        local c=this.new("scripts/coop_tactical_roster_manifest");
        if(!c.configure(role,seed,true) || this.validated(c,own,role,seed,rev)==null) return false;
        this.m.Ticket={At=now,Role=role,Seed=seed,Revision=rev,Codec=c,Own=own,
            Sent=false,Pinned=null,Failed=false};
        return true;
    },

    function tick(rt,ownNow,now)
    {
        local p=this.m.Ticket;
        if(p==null || p.Failed) return null;
        if(!this.scope(rt,p.Role,p.Seed) || ownNow!=p.Own ||
            (typeof now!="integer" && typeof now!="float") || !(now>=p.At && now-p.At<12.0))
        {
            p.Failed=true;
            return null;
        }
        local host=p.Role=="party_A";
        if(!p.Sent)
        {
            local ack=host ? rt.coopNativePublishRosterManifest(p.Own) : rt.coopNativePublishGuestRosterManifest(p.Own);
            p.Sent=ack=="QUEUED";
            return null;
        }
        local other=host ? rt.coopNativeRemoteGuestRosterManifest() : rt.coopNativeRemoteRosterManifest();
        if(p.Pinned!=null && p.Pinned!=other)
        {
            p.Failed=true;
            return null;
        }
        if(this.validated(p.Codec,other,host?"party_B":"party_A",p.Seed,p.Revision)==null) return null;
        p.Pinned=other;
        return {Revision=p.Revision,A=host?p.Own:other,B=host?other:p.Own};
    }
};