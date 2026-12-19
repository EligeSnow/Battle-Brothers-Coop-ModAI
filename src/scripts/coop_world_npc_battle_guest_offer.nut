// An authenticated world-stream document for a stock fight the guest has
// actually selected. It gives the guest a preview, not launch authority.
this.coop_world_npc_battle_guest_offer <- {
    function bounded(c,s,max)
    {
        return typeof s=="string" && s!="0" && c.boundedDecimal(s,max);
    },

    function request(w,seed)
    {
        if(typeof w!="string" || w.len()>172) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(w,59);
        if(f.len()!=8 || f[0]!="WQ1" || f[1]!="seed="+seed || f[2].find("rev=")!=0 ||
           f[3].find("opponent=")!=0 || f[4].find("x=")!=0 || f[5].find("y=")!=0 ||
           f[6]!="join=0" || f[7].find("nonce=")!=0 ||
           !this.bounded(c,seed,"18446744073709551615")) return null;
        local rev=f[2].slice(4), id=f[3].slice(9), nonce=f[7].slice(6),
            xy=this.new("scripts/coop_world_sync").parsePair(f[4].slice(2)+","+f[5].slice(2));
        if(!this.bounded(c,rev,"18446744073709551615") || !this.bounded(c,id,"2147483647") ||
           !this.bounded(c,nonce,"2147483647") || xy==null) return null;
        return {Wire=w,Seed=seed,Opponent=id,Nonce=nonce,X=xy.X,Y=xy.Y,Revision=rev};
    },

    function build(req,cohort,cat,night)
    {
        if(req==null || cohort==null || cohort.Role!="party_B" || cohort.Target==null ||
           cohort.Tile==null || cohort.Target.getID().tostring()!=req.Opponent ||
           cohort.Tile.Coords.X!=req.X || cohort.Tile.Coords.Y!=req.Y ||
           typeof night!="bool" || cohort.Tile.TacticalType<=0 || cohort.Tile.TacticalType>255) return null;
        local f=this.new("scripts/coop_world_npc_battle_field"), body=f.encode(cohort,cat);
        if(body==null || f.decode(body,req.Opponent,cat)==null) return null;
        return "NPSB1;rev=0;NPC_ENGAGEMENT1;seed="+req.Seed+";nonce="+req.Nonce+
            ";opponent="+req.Opponent+";at="+req.X+","+req.Y+
            ";terrain="+cohort.Tile.TacticalType+";night="+(night?1:0)+";"+body;
    },

    function resolve(w,req,world,ownTile,catalog)
    {
        if(typeof w!="string" || w.len()>3800 || req==null || world==null || ownTile==null ||
           !world.isValidTile(req.X,req.Y)) return null;
        local tile=world.getTile(req.X,req.Y);
        if(tile==null || !tile.IsDiscovered || ownTile.getDistanceTo(tile)>2 ||
           tile.TacticalType<1 || tile.TacticalType>255) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(w,59);
        if(f.len()<14 || f[0]!="NPSB1" || f[1]!="rev=0" || f[2]!="NPC_ENGAGEMENT1" ||
           f[3]!="seed="+req.Seed || f[4]!="nonce="+req.Nonce || f[5]!="opponent="+req.Opponent ||
           f[6]!="at="+req.X+","+req.Y || f[7]!="terrain="+tile.TacticalType ||
           (f[8]!="night=0" && f[8]!="night=1")) return null;
        local body=f[9];
        for(local i=10;i<f.len();++i) body+=";"+f[i];
        local d=this.new("scripts/coop_world_npc_battle_field").decode(body,req.Opponent,catalog);
        if(d==null) return null;
        return {Seed=req.Seed,Opponent=req.Opponent,Nonce=req.Nonce,X=req.X,Y=req.Y,Stock=d.Stock,
            Terrain=tile.TacticalType,Night=f[8]=="night=1",Wire=body};
    },

    // Recheck the exact selected NPC with the position already accepted by
    // the host. WQ1 coordinates name the target, never the player position.
    function hostCohort(rt,world,req,gate)
    {
        if(rt==null || world==null || req==null ||
           rt.coopNativeSessionSeed()!=req.Seed || rt.coopNativePeerLink()!="LIVE" ||
           rt.coopNativeWorldPhase()!="WORLD" || rt.coopNativeWorldPauseState()!="RUNNING") return null;
        local codec=this.new("scripts/coop_encounter_snapshot"), raw=rt.coopNativeWorldSnapshot();
        if(typeof raw!="string" || raw.len()>160) return null;
        local v=codec.pieces(raw,59);
        if(v.len()!=6 || v[0]!="W1" || v[1].find("seq=")!=0 || v[2]!="seed="+req.Seed ||
           v[3].find("A=")!=0 || v[4].find("B=")!=0 || v[5].find("tick=")!=0 ||
           !this.bounded(codec,v[1].slice(4),"18446744073709551615")) return null;
        local pos=this.new("scripts/coop_world_sync").parsePair(v[4].slice(2));
        if(pos==null || !world.isValidTile(pos.X,pos.Y) || !world.isValidTile(req.X,req.Y)) return null;
        local u=world.getEntityByID(req.Opponent.tointeger()), near=world.getTile(pos.X,pos.Y);
        local q=this.new("scripts/coop_world_npc_battle_entry").inspect(world,world.Combat,u,"party_B",near,gate,rt);
        return q!=null && q.Tile.Coords.X==req.X && q.Tile.Coords.Y==req.Y ? q:null;
    },

    function prepared(seed,stock,nonce,id)
    {
        local c=this.new("scripts/coop_encounter_snapshot");
        if(!this.bounded(c,seed,"18446744073709551615") || !this.bounded(c,stock,"2147483647") ||
           !this.bounded(c,nonce,"2147483647") || !this.bounded(c,id,"2147483647")) return null;
        return "TA1;seed="+seed+";battle="+stock+";epoch=1;company=party_B;slot=1;nonce="+nonce+
            ";kind=encounter-source-ready;source="+id;
    },

    // Caller owns the sole WQ1 inbox and passes a guest readiness receipt;
    // a transport ACK alone must never allocate a native encounter.
    function finalize(rt,world,ticket,receipt,gate,catalog,now)
    {
        if(ticket==null || !("SentAt" in ticket) || ticket.SentAt==null ||
           now<ticket.SentAt || now-ticket.SentAt>9.0 ||
           receipt!=this.prepared(ticket.Req.Seed,ticket.Stock,ticket.Req.Nonce,ticket.Req.Opponent) ||
           typeof receipt!="string") return null;
        local q=this.hostCohort(rt,world,ticket.Req,gate);
        if(q==null || q.StockId.tostring()!=ticket.Stock ||
           this.build(ticket.Req,q,catalog,!world.getTime().IsDaytime)!=ticket.Wire) return null;
        local answer=rt.coopNativeDecideGuestWorldEncounter("solo|"+ticket.Req.Wire);
        local c=this.new("scripts/coop_encounter_snapshot");
        return typeof answer=="string" && answer.find("ADMITTED:")==0 &&
               this.bounded(c,answer.slice(9),"18446744073709551615") ? answer.slice(9):null;
    },

    function assignment(view,field)
    {
        if(view==null || field==null || view.B.Id=="0" || view.B.Opponent!=field.Opponent ||
           view.B.Authority!="party_B" || view.B.Entry!=0 || view.B.Edge!=0 ||
           view.A.Id==view.B.Id) return null;
        return {Kind="npc_stock_intervention",Role="party_B",Authority="party_B",
            Opponent=field.Opponent,Encounter=view.B.Id};
    }
};