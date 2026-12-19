// One reader for native "n" on a verified pair. Routing is not consent.
// A held message is intentionally not overwritten or carried across a session.
this.coop_guest_neutral_inbox <- {
    m={Root=null,Role=null,Seed=null,Hold=null},

    function configure(rt,paired)
    {
        if(this.m.Root!=null || rt==null || paired!=true) return false;
        local role=rt.coopNativeLocalPartyId(), seed=rt.coopNativeSessionSeed();
        local c=this.new("scripts/coop_encounter_snapshot");
        if((role!="party_A" && role!="party_B") || typeof seed!="string" ||
            seed=="0" || !c.boundedDecimal(seed,"18446744073709551615")) return false;
        this.m.Root=rt;
        this.m.Role=role;
        this.m.Seed=seed;
        return true;
    },

    function accepts(prefix)
    {
        return this.m.Role=="party_A" ? (prefix=="GN1" || prefix=="GV1") : (prefix=="GO1" || prefix=="GA1");
    },

    function take(rt,prefix,now)
    {
        if(rt==null || rt!=this.m.Root) return "UNAVAILABLE";
        if(rt.coopNativeLocalPartyId()!=this.m.Role || rt.coopNativeSessionSeed()!=this.m.Seed ||
            rt.coopNativePeerLink()!="LIVE" || rt.coopNativeWorldPhase()!="WORLD")
        {
            this.m.Hold=null;
            return "UNAVAILABLE";
        }
        local t=typeof now;
        if(!this.accepts(prefix) || (t!="integer" && t!="float") || !(now>=0 && now<1.0e12))
            return "UNAVAILABLE";
        local h=this.m.Hold;
        if(h!=null && (now<h.At || now-h.At>=4.0))
        {
            this.m.Hold=null;
            h=null;
        }
        if(h==null)
        {
            local wire=rt.coopNativeTakeApplication("n");
            if(typeof wire!="string" || wire.len()<=4 || wire.len()>128 ||
                wire[3]!=59 || !this.accepts(wire.slice(0,3)) ||
                wire.find(";seed="+this.m.Seed+";")!=3) return "UNAVAILABLE";
            h={Wire=wire,At=now,Type=wire.slice(0,3)};
            this.m.Hold=h;
        }
        if(h.Type!=prefix) return "UNAVAILABLE";
        this.m.Hold=null;
        return h.Wire;
    }
};