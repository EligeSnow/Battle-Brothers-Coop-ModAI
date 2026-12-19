// Host-defensive field offer: only catalogue troop IDs, never remote script
// paths or serialized actors. The caller owns the authenticated document lane,
// user/session scope and the native encounter reservation.
this.coop_guest_defense_offer <- {
    function bounded(c,v,max,zero=false)
    {
        return typeof v=="string" && (zero || v!="0") && c.boundedDecimal(v,max);
    },

    function build(d,catalog)
    {
        local c=this.new("scripts/coop_encounter_snapshot");
        if(typeof d!="table" || typeof catalog!="table" ||
            !this.bounded(c,d.Seed,"18446744073709551615") ||
            !this.bounded(c,d.RosterRevision,"18446744073709551615") ||
            !this.bounded(c,d.World,"18446744073709551615") ||
            typeof d.Serial!="integer" || d.Serial<1 || d.Serial>999999999 ||
            typeof d.Terrain!="integer" || d.Terrain<1 || d.Terrain>255 ||
            typeof d.X!="integer" || typeof d.Y!="integer" ||
            typeof d.Night!="bool" || !this.bounded(c,d.Opponent,"2147483647") ||
            this.new("scripts/coop_hostile_troop_manifest").decode(d.Opponents,d.Opponent,catalog)==null)
            return null;
        local wire="GF1;seed="+d.Seed+";ticket="+d.Serial+";rm="+d.RosterRevision+
            ";world="+d.World+";npc="+d.Opponent+";at="+d.X+","+d.Y+";terrain="+d.Terrain+
            ";night="+(d.Night?1:0)+";"+d.Opponents;
        return wire.len()<=900 ? wire:null;
    },

    function resolve(w,seed,tile,ownRoster,catalog)
    {
        if(typeof w!="string" || w.len()>900 || tile==null || !tile.IsDiscovered ||
            typeof ownRoster!="table" || ownRoster.id!="party_B" || ownRoster.seed!=seed ||
            ownRoster.brothers.len()<1 || ownRoster.brothers.len()>12)
            return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(w,59);
        if(f.len()!=12 || f[0]!="GF1" || f[1]!="seed="+seed || f[2].find("ticket=")!=0 ||
            f[3]!="rm="+ownRoster.revision || f[4].find("world=")!=0 || f[5].find("npc=")!=0 ||
            f[6].find("at=")!=0 || f[7].find("terrain=")!=0 || (f[8]!="night=0" && f[8]!="night=1")) return null;
        local serial=f[2].slice(7), terrain=f[7].slice(8);
        local point=this.new("scripts/coop_world_sync").parsePair(f[6].slice(3));
        if(!this.bounded(c,serial,"999999999") || !this.bounded(c,terrain,"255") || point==null ||
            point.X!=tile.Coords.X || point.Y!=tile.Coords.Y || terrain.tointeger()!=tile.TacticalType)
            return null;
        local d={Seed=seed, Serial=serial.tointeger(), RosterRevision=ownRoster.revision,
            World=f[4].slice(6), Opponent=f[5].slice(4), X=point.X,Y=point.Y,Terrain=terrain.tointeger(),
            Night=f[8]=="night=1", Opponents=f[9]+";"+f[10]+";"+f[11], Defending="party_B"};
        if(this.build(d,catalog)!=w) return null;
        return d;
    },

    // Echo a stable exact offer identity only when the guest has validated
    // this scene and its own roster. A transport ACK does not mean prepared.
    function receipt(d)
    {
        return "GR1;seed="+d.Seed+";ticket="+d.Serial+";rm="+d.RosterRevision+
            ";world="+d.World+";npc="+d.Opponent+";at="+d.X+","+d.Y+
            ";terrain="+d.Terrain+";night="+(d.Night?1:0)+";"+d.Opponents;
    },

    function assignment(view,d)
    {
        if(view==null || d==null || view.A.Id!="0" || view.B.Id=="0" ||
            view.B.Opponent!=d.Opponent || view.B.Authority!="party_B" ||
            view.B.Entry!=0 || view.B.Edge!=0) return null;
        return {Kind="npc_guest_defense",Role="party_B",Authority="party_B",
            Opponent=d.Opponent,Encounter=view.B.Id};
    }
};
