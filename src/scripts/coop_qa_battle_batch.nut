// QA-only battle matrix. Each row is an independent action contract.
this.coop_qa_battle_batch <- {
    function code(x,prefix)
    {
        if(typeof x!="string" || x.find(prefix)!=0 || x.len()<prefix.len()+1 || x.len()>100) return false;
        foreach(c in x) if(c!=46 && c!=47 && c!=95 && (c<97 || c>122) && (c<48 || c>57)) return false;
        return true;
    },
    function compile(rows)
    {
        if(typeof rows!="array" || rows.len()!=16) return null;
        local order=[], enemy=[], keys={}, skills={};
        for(local i=0;i<rows.len();i++)
        {
            local r=rows[i];
            if(typeof r!="table" || !("Key" in r) || !("Weapon" in r) || !("Skill" in r) ||
                !("Range" in r) || !("Effect" in r) || !this.code(r.Key,"lane.") ||
                !this.code(r.Weapon,"weapons/") || !this.code(r.Skill,"actives.") ||
                typeof r.Range!="integer" || r.Range<1 || r.Range>2 ||
                (r.Effect!="DAMAGE" && r.Effect!="ARMOR" && r.Effect!="HEAD" && r.Effect!="BYPASS") ||
                r.Key in keys || r.Skill in skills) return null;
            keys[r.Key]<-true;skills[r.Skill]<-true;
            local owner=i<8?"party_A":"party_B", slot=(i%8)+1;
            // Relative priority tiers, not irreversible engine overrides.
            order.push({Id=r.Key+":player",Spec=r,Owner=owner,Slot=slot,Target=i+1,Initiative=240-i});
            enemy.push({Id=r.Key+":enemy",Spec=r,Owner="enemy",Slot=i+1,Target=slot,TargetOwner=owner,Initiative=120-i});
        }
        order.extend(enemy);
        return order;
    },
    function makeLedger(order)
    {
        if(typeof order!="array" || order.len()!=32) return null;
        local byId={};
        foreach(r in order){if(r.Id in byId)return null;byId[r.Id]<-{Plan=r,Seen={},Status="PENDING"};}
        return byId;
    },
    function evidence(ledger,id,peer,r)
    {
        if(ledger==null || !(id in ledger) || (peer!="party_A" && peer!="party_B") || typeof r!="table") return false;
        local row=ledger[id];
        if(peer in row.Seen) return false;
        foreach(k in ["Owner","Slot","Skill","Outcome","APBefore","APAfter","Target","Digest"])
            if(!(k in r)) return false;
        if(r.Owner!=row.Plan.Owner || r.Slot!=row.Plan.Slot || r.Skill!=row.Plan.Spec.Skill || r.Target!=row.Plan.Target ||
            typeof r.APBefore!="integer" || typeof r.APAfter!="integer" || r.APBefore<0 || r.APAfter<0 ||
            r.APBefore>99 || r.APAfter>99 || typeof r.Digest!="string" || r.Digest.len()==0 || r.Digest.len()>96 ||
            (r.Outcome!="HIT" && r.Outcome!="MISS" && r.Outcome!="REFUSED")) return false;
        if(r.Outcome!="REFUSED" && r.APAfter>r.APBefore) return false;
        if(r.Outcome=="REFUSED" && r.APAfter!=r.APBefore) return false;
        row.Seen[peer] <- r;
        if(row.Seen.len()!=2) return true;
        local a=row.Seen.party_A,b=row.Seen.party_B;
        local agrees=a.Outcome==b.Outcome && a.APBefore==b.APBefore && a.APAfter==b.APAfter && a.Digest==b.Digest;
        row.Status=agrees ? (a.Outcome=="REFUSED" ? "REFUSED" : (a.Outcome=="MISS"?"AGREED_MISS":"AGREED_HIT")) : "DIVERGED";
        return true;
    }
};

