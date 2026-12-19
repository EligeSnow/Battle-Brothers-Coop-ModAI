// Prepared source for a two-sided stock NPC engagement. This layer has no
// launch authority and never mutates parties, factions, or script paths.
this.coop_world_npc_battle_field <- {
    function catalogs(known)
    {
        if(typeof known!="table") return null;
        local h=this.new("scripts/coop_hostile_troop_manifest").localCatalog(known),
            n=this.new("scripts/coop_neutral_field_scene_plan").neutralCatalog(known);
        return n==null ? null : {H=h,N=n};
    },

    function encode(cohort,c)
    {
        if(cohort==null || c==null || cohort.Parties.len()<2 || cohort.Parties.len()>8) return null;
        local result=[];
        foreach(p in cohort.Parties)
        {
            local u=p.Party, id=p.Id.tostring(), rows=u.getTroops(), tokens=[];
            if(rows.len()!=p.Count || rows.len()<1 || rows.len()>24 || u.getFaction()!=p.Faction ||
               p.Faction<=0 || p.Faction>=32 || u.getCombatID()!=cohort.StockId) return null;
            foreach(t in rows)
            {
                if(typeof t!="table" || !("ID" in t) || !("Variant" in t) || !("Row" in t) ||
                   !("Script" in t) || ("Callback" in t && t.Callback!=null) ||
                   ("Name" in t && t.Name!="")) return null;
                local key=t.ID+","+t.Variant+","+t.Row+"|"+t.Script;
                if(key in c.H.ByNative) tokens.push("H,"+c.H.ByNative[key]);
                else if(key in c.N.ByNative) tokens.push("N,"+c.N.ByNative[key]);
                else return null;
            }
            // Keep the original within-party roster order, including duplicates.
            local desc=id+","+p.Faction+","+(u.isAlliedWithPlayer()?"1":"0");
            foreach(key in tokens) desc+="|"+key;
            result.push(desc);
        }
        local wire="NB1;stock="+cohort.StockId+";target="+cohort.Target.getID();
        foreach(d in result) wire+=";"+d;
        return wire.len()<=3400 ? wire:null;
    },

    function decode(wire,expected,c)
    {
        if(typeof wire!="string" || wire.len()>3400 || c==null) return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local f=codec.pieces(wire,59);
        if(f.len()<5 || f.len()>11 || f[0]!="NB1" || f[1].find("stock=")!=0 || f[2]!="target="+expected ||
           !codec.boundedDecimal(expected,"2147483647") || expected=="0") return null;
        local s=f[1].slice(6);
        if(s=="0" || !codec.boundedDecimal(s,"2147483647")) return null;
        local out=[], signals={}, prev=0, total=0, anyTarget=false, opponentFaction=null;
        for(local i=3;i<f.len();++i)
        {
            local rows=codec.pieces(f[i],124), hdr=codec.pieces(rows[0],44);
            if(rows.len()<2 || rows.len()>25 || hdr.len()!=3 ||
               !codec.boundedDecimal(hdr[0],"2147483647") || !codec.boundedDecimal(hdr[1],"31") ||
               hdr[1]=="0" || (hdr[2]!="0" && hdr[2]!="1")) return null;
            local id=hdr[0].tointeger(), faction=hdr[1].tointeger(), ally=hdr[2]=="1", troops=[];
            if(id<=prev || (faction in signals && signals[faction]!=ally)) return null;
            prev=id;
            if(!(faction in signals)) signals[faction]<-ally;
            if(hdr[0]==expected)
            {
                if(ally) return null;
                opponentFaction=faction; anyTarget=true;
            }
            for(local k=1;k<rows.len();++k)
            {
                local x=rows[k];
                if(x.len()<3) return null;
                local key=x.slice(2), bag=x.find("H,")==0?c.H:(x.find("N,")==0?c.N:null);
                if(bag==null || !(key in bag.ByToken)) return null;
                local q=bag.ByToken[key];
                if(bag.ByNative[q.Identity]!=key || ++total>48) return null;
                troops.push({Script=q.Script,Type=q.Type,Variant=q.Variant,Row=q.Row});
            }
            out.push({Id=id,Faction=faction,Allied=ally,Troops=troops});
        }
        if(!anyTarget || signals.len()<2) return null;
        return {Stock=s,Opponent=expected,OpponentFaction=opponentFaction,Parties=out,TroopCount=total};
    }
};