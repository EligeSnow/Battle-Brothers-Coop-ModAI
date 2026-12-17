// Production admission for the tested claim-ledger machinery. The native
// trusted driver chooses this type only for an agreed real ITL1 board.
this.coop_item_claim_production_ledger <- this.inherit("scripts/coop_item_claim_ledger", {
    m={},
    function armProduction(_codec,_seed,_battle,_site,_wire)
    {
        if(this.m.Board!=null || _codec==null || typeof _wire!="string" ||
           _wire.len()==0 || _wire.len()>900) return false;
        local rows=_codec.decode(_seed,_battle,_site,_wire);
        if(rows==null || rows.len()<1 || rows.len()>32) return false;
        this.m.Board=_seed+":"+_battle+":"+_site;
        this.m.Source=_wire;
        this.m.Slots=[];
        foreach(r in rows) this.m.Slots.push({Serial=r.Serial,Status="AVAILABLE",Owner=null,Token=null});
        this.m.Requests={party_A={},party_B={}};
        this.m.Highest={party_A=0,party_B=0};
        return true;
    }
});
