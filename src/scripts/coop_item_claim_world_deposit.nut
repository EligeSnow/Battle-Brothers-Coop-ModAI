// World-return write gate for an already acknowledged local trophy plan.
// The owning checkpoint routine must store the returned receipt with the same stash.
this.coop_item_claim_world_deposit <- {
    m={Ticket=null,State="OFF",Receipt=null},
    function prime(_phase,_plans,_verified,_stash)
    {
        if(this.m.State!="OFF" || _phase==null || !_phase.m.PlansExposed ||
            typeof _plans!="array" || _plans.len()>32 || typeof _verified!="function" || _stash==null)
            return false;
        local c=_phase.m.C;
        if(c==null || !_verified(c.Seed,c.Battle,c.Site,c.Role,_stash)) return false;
        local board=c.Seed+":"+c.Battle+":"+c.Site, copy=[], seen={}, objects={};
        foreach(row in _plans)
        {
            if(typeof row!="table" || !("Token" in row) || !("Plan" in row) || !(row.Token in _phase.m.Stage))
                return false;
            local staged=_phase.m.Stage[row.Token], p=row.Plan;
            if(staged.Code!="COMMITTED" || staged.Plan!=p || typeof p!="table" ||
                !("Object" in p) || p.Object==null || !("Serial" in p) ||
                typeof p.Serial!="integer" || p.Serial<1 || p.Serial>32 ||
                row.Token.find(board+":"+c.Role+":"+p.Serial+":")!=0 || p.Serial in seen)
                return false;
            local instance=p.Object.getInstanceID();
            if(typeof instance!="integer" || instance<=0 || instance in objects) return false;
            seen[p.Serial] <- true; objects[instance] <- true;
            copy.push({Serial=p.Serial,Object=p.Object,ID=instance,Token=row.Token});
        }
        local stagedCount=0;
        foreach(e in _phase.m.Stage) if(e.Code=="COMMITTED") ++stagedCount;
        if(stagedCount!=copy.len()) return false;
        copy.sort(@(a,b) a.Serial<=>b.Serial);
        this.m.Ticket={Seed=c.Seed,Battle=c.Battle,Site=c.Site,Role=c.Role,Board=board,
                       Stash=_stash,Rows=copy,Verified=_verified};
        if(!this.preflight(_stash))
        {
            this.m.Ticket=null;
            return false;
        }
        this.m.State="READY";
        return true;
    },
    function counts(_stash,_row)
    {
        local n=0;
        foreach(item in _stash.getItems())
            if(item!=null && item.getInstanceID()==_row.ID)
            {
                if(item!=_row.Object) return -1;
                ++n;
            }
        return n;
    },
    function preflight(_stash)
    {
        local t=this.m.Ticket;
        if(t==null || _stash!=t.Stash || !t.Verified(t.Seed,t.Battle,t.Site,t.Role,_stash) ||
            (!_stash.isResizable() && _stash.getNumberOfEmptySlots()<t.Rows.len())) return false;
        foreach(row in t.Rows) if(this.counts(_stash,row)!=0) return false;
        return true;
    },
    function commit(_stash,_saveWithReceipt)
    {
        if(this.m.State!="READY" || typeof _saveWithReceipt!="function" || !this.preflight(_stash))
            return false;
        // Irrecoverable or ambiguous writes stay frozen. Never retry by adding
        // another copy or by rolling forward an unmatched save.
        this.m.State="WRITING";
        local t=this.m.Ticket, tokens=[];
        try
        {
            foreach(row in t.Rows)
            {
                if(_stash.add(row.Object)==null || this.counts(_stash,row)!=1)
                {
                    this.m.State="FROZEN"; return false;
                }
                tokens.push(row.Token);
            }
            local receipt={Board=t.Board,Role=t.Role,Tokens=tokens};
            if(!_saveWithReceipt(receipt)) {this.m.State="FROZEN"; return false;}
            this.m.Receipt=receipt;
            this.m.State="DONE";
            return true;
        }
        catch(e)
        {
            this.m.State="FROZEN"; return false;
        }
    }
};
