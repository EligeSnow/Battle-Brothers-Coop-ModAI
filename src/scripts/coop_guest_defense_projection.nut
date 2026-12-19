// Host-side freshness gate for guest defense metadata. The authenticated
// lane supplies the sender; RM2 remains on its existing roster stream.
this.coop_guest_defense_projection <- {
    m={Record=null,Floor="0",PulseFloor=0,Seed=null},

    function scope(rt,role)
    {
        return rt!=null && rt.coopNativeLocalPartyId()==role && rt.coopNativePeerLink()=="LIVE";
    },

    function timing(now)
    {
        return (typeof now=="integer" || typeof now=="float") && now>=0 && now<1.0e12;
    },

    function encode(d)
    {
        return "GD1;seed="+d.Seed+";roster="+d.Roster+";world="+d.World+
            ";at="+d.X+","+d.Y+";min="+d.Min+";max="+d.Max+";pulse="+d.Pulse;
    },

    function parse(raw)
    {
        if(typeof raw!="string" || raw.len()<42 || raw.len()>142) return null;
        local c=this.new("scripts/coop_encounter_snapshot");
        local f=c.pieces(raw,59);
        if(f.len()!=8 || f[0]!="GD1" || f[1].slice(0,5)!="seed=" || f[2].slice(0,7)!="roster=" ||
            f[3].slice(0,6)!="world=" || f[4].slice(0,3)!="at=" ||
            f[5].slice(0,4)!="min=" || f[6].slice(0,4)!="max=" || f[7].slice(0,6)!="pulse=") return null;
        local seed=f[1].slice(5), rev=f[2].slice(7), seq=f[3].slice(6), mi=f[5].slice(4), ma=f[6].slice(4);
        foreach(v in [seed,rev,seq])
            if(v=="0" || !c.boundedDecimal(v,"18446744073709551615")) return null;
        if(!c.boundedDecimal(mi,"64") || ma=="0" || !c.boundedDecimal(ma,"64") || mi.tointeger()>ma.tointeger())
            return null;
        local pulse=f[7].slice(6);
        if(pulse=="0" || !c.boundedDecimal(pulse,"999999999")) return null;
        local p=this.new("scripts/coop_world_sync").parsePair(f[4].slice(3));
        if(p==null) return null;
        local d={Seed=seed,Roster=rev,World=seq,X=p.X,Y=p.Y,Min=mi.tointeger(),Max=ma.tointeger(),Pulse=pulse.tointeger()};
        return this.encode(d)==raw ? d:null;
    },

    function acceptedWorld(sync,seed)
    {
        if(sync==null || !("m" in sync) || sync.m.ExpectedSeed!=seed ||
            typeof sync.m.LastSnapshotText!="string") return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(sync.m.LastSnapshotText,59);
        if(f.len()!=6 || f[0]!="W1" || f[1]!="seq="+sync.m.LastSequence ||
            f[2]!="seed="+seed || f[4].slice(0,2)!="B=") return null;
        return sync.parsePair(f[4].slice(2));
    },

    function guestDocument(rt,sync,own,assets,player,pulse)
    {
        if(!this.scope(rt,"party_B") || sync==null || sync.m.LocalId!="party_B" ||
            typeof own!="table" || !("id" in own) || own.id!="party_B" ||
            !("seed" in own) || !("revision" in own) || own.seed!=rt.coopNativeSessionSeed() ||
            typeof own.revision!="string" || assets==null || player==null || !player.isAlive() ||
            !player.isPlayerControlled()) return null;
        local b=this.acceptedWorld(sync,own.seed), t=player.getTile();
        if(b==null || t==null || t.Coords.X!=b.X || t.Coords.Y!=b.Y) return null;
        local d={Seed=own.seed,Roster=own.revision,World=sync.m.LastSequence,X=b.X,Y=b.Y,
            Min=assets.getBrothersScaleMin(),Max=assets.getBrothersScaleMax(),Pulse=pulse};
        if(typeof d.Min!="integer" || typeof d.Max!="integer" || typeof pulse!="integer" || pulse<1 || pulse>999999999) return null;
        local wire=this.encode(d);
        return this.parse(wire)!=null ? wire:null;
    },

    function roster(rt)
    {
        local c=this.new("scripts/coop_tactical_roster_manifest");
        if(!c.configure("party_A",rt.coopNativeSessionSeed(),true)) return null;
        local wire=rt.coopNativeRemoteGuestRosterManifest();
        return typeof wire=="string" && wire.find("RM2|")==0 ?
            c.parseReport(wire,"party_B",rt.coopNativeSessionSeed()):null;
    },

    function accept(rt,sync,wire,now)
    {
        if(!this.scope(rt,"party_A") || !this.timing(now) || sync==null || sync.m.LocalId!="party_A") return false;
        local d=this.parse(wire), s=this.new("scripts/coop_world_sync");
        if(d==null || d.Seed!=rt.coopNativeSessionSeed() ||
            (this.m.Seed!=null && (this.m.Seed!=d.Seed || s.compareDecimal(d.World,this.m.Floor)<0 || d.Pulse<=this.m.PulseFloor)) ||
            s.compareDecimal(d.World,sync.m.LastSequence)>0 ||
            (this.m.Record!=null && now<this.m.Record.At)) return false;
        local b=this.acceptedWorld(sync,d.Seed), roster=this.roster(rt);
        if(b==null || b.X!=d.X || b.Y!=d.Y || roster==null || roster.revision!=d.Roster) return false;
        this.m.Record={Doc=d,At=now};
        this.m.Seed=d.Seed;
        this.m.Floor=d.World; this.m.PulseFloor=d.Pulse;
        return true;
    },

    function current(rt,sync,paused,now)
    {
        local r=this.m.Record;
        if(r==null || !this.scope(rt,"party_A") || !this.timing(now) || typeof paused!="bool" || paused ||
            now<r.At || now-r.At>3.0 || rt.coopNativeSessionSeed()!=r.Doc.Seed) return null;
        local b=this.acceptedWorld(sync,r.Doc.Seed), roster=this.roster(rt);
        if(b==null || b.X!=r.Doc.X || b.Y!=r.Doc.Y || roster==null || roster.revision!=r.Doc.Roster)
            return null;
        return this.new("scripts/coop_guest_defense_target").fromWorldSync(rt,sync,roster,r.Doc.Min,r.Doc.Max,false);
    }
};
