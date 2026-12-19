// Host is the last company in a verified neutral encounter after B
// withdrew independently. Only the native PlayerRetreated outcome may
// close this path. No victory, loot, world party removal, or faction edit.
this.coop_neutral_host_withdrawal <- {
    m={Ticket=null, Settlement=null, Completed=false, Applied=false},
    function exactParty(world,pin)
    {
        if(world==null || pin==null || pin.NPC==null) return false;
        local n=world.getEntityByID(pin.Opponent.tointeger());
        return n==pin.NPC && n.isAlive() && n.isParty() && !n.isPlayerControlled() &&
            n.getID().tostring()==pin.Opponent && n.getFaction()==pin.Faction;
    },

    function available(rt,pin)
    {
        return rt!=null && pin!=null && pin.Role=="party_A" &&
            rt.coopNativeLocalPartyId()=="party_A" && rt.coopNativeSessionSeed()==pin.Seed &&
            rt.coopNativePeerLink()=="LIVE";
    },

    function hostScope(e,pin)
    {
        return e!=null && e.A.Id==pin.Encounter && e.A.Opponent==pin.Opponent &&
            e.A.Authority=="party_A" && e.B.Id!=pin.Encounter;
    },

    // Stock World.Assets stores crowns as a float. Keep the exact balance
    // (no rounding or payout); reject non-numeric and non-finite values.
    function validBalance(money)
    {
        local kind=typeof money;
        return (kind=="integer" || kind=="float") && money>=0 && money-money==0;
    },

    function prepare(rt,pin,world,tactical,rows,rules,money)
    {
        if(this.m.Ticket!=null || !this.available(rt,pin) || !this.exactParty(world,pin) ||
            tactical==null || !tactical.Entities.isCombatFinished() ||
            tactical.Entities.getCombatResult()!=rules.PlayerRetreated ||
            !this.validBalance(money)) return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(!this.hostScope(e,pin)) return false;
        local s=this.new("scripts/coop_retreat_world_settlement");
        local p=s.capture(rows,tactical.getRetreatRoster(),"party_A",pin.Encounter);
        if(p==null) return false;
        this.m.Settlement=s;
        this.m.Ticket={Pin=pin,Rows=p,Revision=e.Revision,Money=money};
        return true;
    },

    function close(rt,world)
    {
        local t=this.m.Ticket;
        if(t==null || this.m.Completed || !this.available(rt,t.Pin) || !this.exactParty(world,t.Pin))
            return false;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(!this.hostScope(e,t.Pin) ||
            rt.coopNativeFinalizeHostWorldAdmission("complete|"+t.Pin.Encounter+"|"+t.Pin.Opponent)!="COMPLETED")
            return false;
        this.m.Completed=true;
        return true;
    },

    function apply(rt,world,roster,money)
    {
        local t=this.m.Ticket;
        if(t==null || !this.m.Completed || this.m.Applied || !this.validBalance(money) || money!=t.Money ||
            !this.available(rt,t.Pin) || !this.exactParty(world,t.Pin)) return null;
        local e=this.new("scripts/coop_encounter_snapshot").decode(rt.coopNativeEncounterSnapshot());
        if(e==null || e.A.Id!="0" || e.B.Id==t.Pin.Encounter ||
            this.new("scripts/coop_world_sync").compareDecimal(e.Revision,t.Revision)<=0) return null;
        local final=this.m.Settlement.applyOwn(t.Rows,t.Rows.Proof,"party_A",t.Pin.Encounter,roster);
        if(final!=null) this.m.Applied=true;
        return final;
    }
};