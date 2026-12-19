// Hold a single real map NPC only while native E1 assigns that NPC to an
// active guest defense. Do not mark the NPC dead, change faction, or remove
// its visible map marker. A transient missing view is not proof of settlement.
this.coop_guest_defense_world_hold <- {
    m={Ticket=null},

    function scope(e,id,npc)
    {
        return e!=null && e.B.Id==id && e.B.Opponent==npc && e.B.Authority=="party_B";
    },

    function available(rt,world,t)
    {
        return rt!=null && world!=null && t!=null && rt.coopNativeLocalPartyId()=="party_A" &&
            rt.coopNativeSessionSeed()==t.Seed && world.getEntityByID(t.NPC.getID())==t.NPC &&
            t.NPC.isAlive() && t.NPC.isParty() && !t.NPC.isInCombat();
    },

    function arm(rt,world,id,p)
    {
        if(this.m.Ticket!=null || rt==null || world==null || typeof id!="string" ||
            typeof p!="table" || p.Enemy==null || p.Enemy.getID().tostring()!=p.Opponent ||
            rt.coopNativePeerLink()!="LIVE") return false;
        local t={Seed=p.Seed,ID=id,EntityID=p.Opponent,NPC=p.Enemy,Applied=null,
            OldAI=p.Enemy.isAttackableByAI(),OldStun=p.Enemy.m.StunTime};
        local c=this.new("scripts/coop_encounter_snapshot");
        if(!this.available(rt,world,t) ||
           !this.scope(c.decode(rt.coopNativeEncounterSnapshot()),id,p.Opponent)) return false;
        this.m.Ticket=t;
        t.NPC.setPath(null);
        t.NPC.setDestination(null);
        t.NPC.setAttackableByAI(false);
        return this.refresh(t);
    },

    function refresh(t)
    {
        t.NPC.stun(1.0);
        t.Applied=t.NPC.m.StunTime;
        return true;
    },

    function tick(rt,world)
    {
        local t=this.m.Ticket;
        if(t==null) return "idle";
        if(!this.available(rt,world,t)) return "unavailable";
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(e==null) return "unavailable";
        if(this.scope(e,t.ID,t.EntityID))
        {
            this.refresh(t);
            return "held";
        }
        // Never restore old state to a unit that has been assigned to a
        // different battle or changed its flags outside this controller.
        if(e.A.Opponent==t.EntityID || e.B.Opponent==t.EntityID) return "other-scope";
        if(t.NPC.m.StunTime==t.Applied) t.NPC.m.StunTime=t.OldStun;
        if(t.OldAI && !t.NPC.isAttackableByAI()) t.NPC.setAttackableByAI(true);
        this.m.Ticket=null;
        return "released";
    },

    // Applies to an NPC AI order even if it selected the target before the
    // hold began; prevents a pursuing garrison's already committed attack.
    function blocks(rt,world,unit)
    {
        local t=this.m.Ticket;
        return unit!=null && t!=null && unit.getID()==t.NPC.getID() && this.available(rt,world,t) &&
            this.scope(this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot()),t.ID,t.EntityID);
    }
};
