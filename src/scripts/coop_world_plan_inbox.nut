// Optional sole world-phase reader for location and guest-neutral plans.
// Never consume tactical traffic while the world is not idle. In particular,
// do not install this alongside any other active world-phase stream reader.
this.coop_world_plan_inbox <- {
    m={Root=null,Seed=null,Hold=null},

    function configure(rt,paired)
    {
        if(this.m.Root!=null || rt==null || paired!=true || rt.coopNativeLocalPartyId()!="party_B") return false;
        local seed=rt.coopNativeSessionSeed();
        local c=this.new("scripts/coop_encounter_snapshot");
        if(typeof seed!="string" || seed=="0" || !c.boundedDecimal(seed,"18446744073709551615")) return false;
        this.m.Root=rt;
        this.m.Seed=seed;
        return true;
    },

    function available(rt)
    {
        if(rt==null || rt!=this.m.Root || rt.coopNativeLocalPartyId()!="party_B" ||
            rt.coopNativeSessionSeed()!=this.m.Seed || rt.coopNativePeerLink()!="LIVE" ||
            rt.coopNativeWorldPhase()!="WORLD") return false;
        local v=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        return v!=null && v.A.Id=="0" && v.B.Id=="0";
    },

    function take(rt,kind,now)
    {
        if(rt==null || rt!=this.m.Root) return "UNAVAILABLE";
        if(!this.available(rt)){this.m.Hold=null;return "UNAVAILABLE";}
        if((kind!="LOCATION_PLAN1" && kind!="NEUTRAL_PLAN1" && kind!="NPC_ENGAGEMENT1" && kind!="NPC_STREAM") ||
            (typeof now!="integer" && typeof now!="float") || !(now>=0 && now<1.0e12))
            return "UNAVAILABLE";
        local h=this.m.Hold;
        if(h!=null && (now<h.At || now-h.At>=8.0)){this.m.Hold=null;h=null;}
        if(h==null)
        {
            local w=rt.coopNativeNextNpcEntityStream();
            if(typeof w!="string" || w=="UNAVAILABLE" || w.len()>16384) return "UNAVAILABLE";
            local prefix="NPSB1;rev=0;", a=prefix+"LOCATION_PLAN1;seed="+this.m.Seed+";",
                b=prefix+"NEUTRAL_PLAN1;", c=prefix+"NPC_ENGAGEMENT1;seed="+this.m.Seed+";";
            local actual=w.find(a)==0 ? "LOCATION_PLAN1" : (w.find(b)==0 ? "NEUTRAL_PLAN1" :
                (w.find(c)==0 ? "NPC_ENGAGEMENT1":"NPC_STREAM"));
            // The complete neutral decoder checks the GN1 session/target.
            h={Wire=w,Kind=actual,At=now};
            this.m.Hold=h;
        }
        if(h.Kind!=kind) return "UNAVAILABLE";
        this.m.Hold=null;
        return h.Wire;
    }
};