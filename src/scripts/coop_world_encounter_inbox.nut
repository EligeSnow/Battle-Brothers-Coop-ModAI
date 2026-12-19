// Optional, sole reader of the host's WQ1 inbox. Normal location code uses its
// old path unless a shared reader was installed. Receiving is not approval.
this.coop_world_encounter_inbox <- {
    m={Root=null,Seed=null,Neutral=null,Handle=null,Hold=null,InRead=false,NpcOwns=null,NpcHandle=null},

    function configure(root,neutral,handle,paired)
    {
        if(this.m.Root!=null || paired!=true || root==null || neutral==null ||
            typeof handle!="function" || root.coopNativeLocalPartyId()!="party_A") return false;
        local seed=root.coopNativeSessionSeed(), codec=this.new("scripts/coop_encounter_snapshot");
        if(typeof seed!="string" || seed=="0" || !codec.boundedDecimal(seed,"18446744073709551615"))
            return false;
        this.m.Root=root;
        this.m.Seed=seed;
        this.m.Neutral=neutral;
        this.m.Handle=handle;
        return true;
    },

    function registerNpcEngagement(root,owns,handle)
    {
        if(root!=this.m.Root || this.m.NpcOwns!=null || typeof owns!="function" ||
           typeof handle!="function" || !this.available(root)) return false;
        this.m.NpcOwns=owns;this.m.NpcHandle=handle;
        return true;
    }

    function available(root)
    {
        return root==this.m.Root && root!=null && root.coopNativeLocalPartyId()=="party_A" &&
            root.coopNativePeerLink()=="LIVE" && root.coopNativeWorldPhase()=="WORLD" &&
            root.coopNativeSessionSeed()==this.m.Seed;
    },

    // locationReady=true only inside the location lobby's existing preflight.
    // Idle world polling may route neutral requests but never decide a siege.
    function takeLocation(root,now,locationReady)
    {
        if(!this.available(root))
        {
            this.m.Hold=null;
            return "UNAVAILABLE";
        }
        local t=typeof now;
        if(this.m.InRead || (t!="float" && t!="integer") || !(now>=0 && now<1.0e12))
            return "UNAVAILABLE";
        local held=this.m.Hold;
        if(held!=null)
        {
            if(now<held.At || now-held.At>=10.0)
                this.m.Hold=null;
            else if(locationReady==true)
            {
                this.m.Hold=null;
                return held.Wire;
            }
            else return "UNAVAILABLE";
        }
        local packet=root.coopNativeTakeGuestWorldEncounter();
        if(typeof packet!="string" || packet=="UNAVAILABLE") return "UNAVAILABLE";
        local neutral=this.m.Neutral.owns(packet), npc=false;
        if(!neutral && this.m.NpcOwns!=null) npc=this.m.NpcOwns(packet);
        if(!neutral && !npc)
        {
            if(locationReady==true) return packet;
            this.m.Hold={At=now,Wire=packet};
            return "UNAVAILABLE";
        }
        this.m.InRead=true;
        try
        {
            if(npc) this.m.NpcHandle(packet,now);
            else this.m.Handle(packet,now);
        }
        catch(error)
        {
            this.m.InRead=false;
            throw error;
        }
        this.m.InRead=false;
        return "UNAVAILABLE";
    },

    function pumpNeutral(root,now)
    {
        this.takeLocation(root,now,false);
    }
};
