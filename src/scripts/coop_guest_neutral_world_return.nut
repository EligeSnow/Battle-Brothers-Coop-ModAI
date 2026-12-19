// Return preflight for an agreed real-world neutral patrol, not the
// disposable preview NPC. Does not mint rewards or modify either roster.
// The world performs the stock result only for the exact object on A.
this.coop_guest_neutral_world_return <- {
    m={Ticket=null,Used=false},

    function prepare(rt,admission,field,proof)
    {
        if(this.m.Ticket!=null || rt==null || admission==null || field==null ||
            admission.Authority!="party_B" || rt.coopNativeSessionSeed()!=field.Seed ||
            admission.Role!=rt.coopNativeLocalPartyId() || admission.Opponent!=field.Opponent)
            return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local view=codec.decode(rt.coopNativeEncounterSnapshot());
        if(typeof admission.Encounter!="string" || admission.Encounter=="0" ||
            !codec.boundedDecimal(admission.Encounter,"18446744073709551615") ||
            this.new("scripts/coop_location_admission").agreed(view,field)!=admission.Encounter)
            return false;
        local host=admission.Role=="party_A", npc=null, fid=null;
        if(host)
        {
            if(proof==null || proof.NPC==null || proof.Opponent!=field.Opponent ||
                proof.X!=field.X || proof.Y!=field.Y || proof.Seed!=field.Seed) return false;
            npc=proof.NPC;
            if(!npc.isAlive() || !npc.isParty() || npc.isPlayerControlled() ||
                npc.getID().tostring()!=field.Opponent || ("OnCombatWithPlayerCallback" in npc.m &&
                npc.m.OnCombatWithPlayerCallback!=null)) return false;
            fid=npc.getFaction();
        }
        else if(admission.Role!="party_B" || proof!=null) return false;
        this.m.Ticket={Seed=field.Seed,Opponent=field.Opponent,Encounter=admission.Encounter,
            Role=admission.Role,NPC=npc,Faction=fid};
        return true;
    },

    function check(rt,world,flow)
    {
        local t=this.m.Ticket;
        if(t==null || this.m.Used || rt==null || world==null || flow==null || !flow.m.Closed ||
            flow.m.Ctx==null || flow.m.Ctx.Role!=t.Role || flow.m.Ctx.Encounter!=t.Encounter ||
            flow.m.Ctx.Opponent!=t.Opponent || rt.coopNativeLocalPartyId()!=t.Role ||
            rt.coopNativeSessionSeed()!=t.Seed || typeof flow.m.Result!="string")
            return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(flow.m.Result,59);
        if(f.len()!=7 || f[0]!="WV1" || f[1]!="seed="+t.Seed || f[2]!="id="+t.Encounter ||
            f[3]!="opponent="+t.Opponent || f[4].find("epoch=")!=0 ||
            f[5].find("digest=")!=0 || f[6]!="nonce=91" ||
            f[4]=="epoch=0" || !c.boundedDecimal(f[4].slice(6),"18446744073709551615") ||
            !c.boundedDecimal(f[5].slice(7),"65520")) return null;
        local e=c.decode(rt.coopNativeEncounterSnapshot());
        if(e==null || e.A.Id!="0" || e.B.Id!="0") return null;
        if(t.Role=="party_B") return {Action="await-authoritative-map",NPC=null};
        local npc=world.getEntityByID(t.Opponent.tointeger());
        if(npc==null || npc!=t.NPC || !npc.isAlive() || !npc.isParty() || npc.isPlayerControlled() ||
            npc.getID().tostring()!=t.Opponent || npc.getFaction()!=t.Faction ||
            ("OnCombatWithPlayerCallback" in npc.m && npc.m.OnCombatWithPlayerCallback!=null)) return null;
        return {Action=flow.m.Routed?"preserve-world-party":"retire-exact-party",NPC=npc};
    },

    // Restore the existing world sync only after this role has applied the
    // agreed result. Do not mark the world active during a new scoped fight.
    function worldContinues(rt,flow)
    {
        local t=this.m.Ticket;
        if(t==null || !this.m.Used || rt==null || flow==null || !flow.m.Closed || !flow.m.Applied ||
            flow.m.Ctx==null || flow.m.Ctx.Role!=t.Role || flow.m.Ctx.Encounter!=t.Encounter ||
            flow.m.Ctx.Opponent!=t.Opponent || rt.coopNativeLocalPartyId()!=t.Role ||
            rt.coopNativeSessionSeed()!=t.Seed || rt.coopNativeWorldPhase()!="WORLD")
            return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        return e!=null && e.A.Id=="0" && e.B.Id=="0";
    },

    function commit(rt,world,flow,stockDefeat)
    {
        local result=this.check(rt,world,flow);
        if(result==null || !flow.m.Applied) return false;
        if(result.Action!="retire-exact-party")
        {
            this.m.Used=true;
            return true;
        }
        if(typeof stockDefeat!="function") return false;
        // Never repeat a partially completed world side effect.
        this.m.Used=true;
        return stockDefeat(result.NPC)==true;
    }
};