// Exact stock field plan for a GN1 candidate. The existing NPSB1 stream
// transports this document; the caller owns arbitration with other producers.
// No world entity or script path is accepted from the peer.
this.coop_guest_neutral_field_offer <- {
    function bounded(c,v,max,zero=false)
    {
        return typeof v=="string" && (zero || v!="0") && c.boundedDecimal(v,max);
    },

    function build(gn,serial,rosterRev,terrain,night,npc,catalog)
    {
        local p=this.new("scripts/coop_guest_neutral_nomination").decode(gn);
        local c=this.new("scripts/coop_encounter_snapshot");
        if(p==null || typeof serial!="integer" || serial<1 || serial>999999999 ||
            !this.bounded(c,rosterRev,"18446744073709551615") ||
            typeof terrain!="integer" || terrain<0 || terrain>255 || typeof night!="bool" ||
            typeof catalog!="table" || this.new("scripts/coop_hostile_troop_manifest").decode(
                npc,p.Id.tostring(),catalog)==null) return null;
        return "NPSB1;rev=0;NEUTRAL_PLAN1;serial="+serial+";rm="+rosterRev+
            ";terrain="+terrain+";night="+(night?1:0)+";"+gn+";"+npc;
    },

    // The guest uses its actual last nomination and local tile as witnesses,
    // not values synthesized from the arriving offer.
    function resolve(w,gn,tile,seed,catalog)
    {
        if(typeof w!="string" || w.len()>1720 || tile==null || typeof catalog!="table") return null;
        local p=this.new("scripts/coop_guest_neutral_nomination").decode(gn);
        if(p==null || p.Seed!=seed || !tile.IsDiscovered ||
            tile.Coords.X!=p.X || tile.Coords.Y!=p.Y) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(w,59);
        if(f.len()!=17 || f[0]!="NPSB1" || f[1]!="rev=0" || f[2]!="NEUTRAL_PLAN1" ||
            f[3].find("serial=")!=0 || f[4].find("rm=")!=0 || f[5].find("terrain=")!=0 ||
            (f[6]!="night=0" && f[6]!="night=1")) return null;
        local serial=f[3].slice(7), rev=f[4].slice(3), terrain=f[5].slice(8);
        if(!this.bounded(c,serial,"999999999") || !this.bounded(c,rev,"18446744073709551615") ||
            !this.bounded(c,terrain,"255",true) || tile.TacticalType!=terrain.tointeger()) return null;
        local ht=f[14]+";"+f[15]+";"+f[16];
        local types=this.new("scripts/coop_hostile_troop_manifest").decode(ht,p.Id.tostring(),catalog);
        local night=f[6]=="night=1";
        if(types==null || w!=this.build(gn,serial.tointeger(),rev,terrain.tointeger(),night,ht,catalog))
            return null;
        return {Wire=gn,Seed=seed,Opponent=p.Id.tostring(),X=p.X,Y=p.Y,Family=p.Family,
            Serial=serial.tointeger(),RosterRevision=rev,Terrain=terrain.tointeger(),Night=night,Opponents=ht,Troops=types};
    }
};