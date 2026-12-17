// World-return write gate for an already acknowledged local trophy plan.
// The owning checkpoint routine must store the returned receipt with the same stash.
this.coop_item_claim_world_deposit <- {
    m={Ticket=null,State="OFF",Receipt=null,Refusal="none"},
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
            local instance=this.instanceKey(p.Object);
            if(instance==null || instance in objects) return false;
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
    function instanceKey(_item)
    {
        local id=_item.getInstanceID();
        if(typeof id=="integer") id=id.tostring();
        if(typeof id!="string" || id.len()<1 || id.len()>11) return null;
        local start=id[0]==45 ? 1 : 0;
        if(id.len()<=start || id.len()-start>10 || id[start]==48) return null;
        local limit=start==1 ? "2147483648" : "2147483647", lower=id.len()-start<10;
        for(local i=start;i<id.len();++i)
        {
            if(id[i]<48 || id[i]>57 || (!lower && id[i]>limit[i-start])) return null;
            if(!lower && id[i]<limit[i-start]) lower=true;
        }
        // Native IDs are local only; nothing here allocates IDs from a peer.
        return id;
    },
    function counts(_stash,_row)
    {
        local n=0;
        foreach(item in _stash.getItems())
            if(item!=null && this.instanceKey(item)==_row.ID)
            {
                if(item!=_row.Object) return -1;
                ++n;
            }
        return n;
    },
    function preflight(_stash)
    {
        local t=this.m.Ticket;
        this.m.Refusal="stash-identity";
        if(t==null || _stash!=t.Stash) return false;
        this.m.Refusal="scope";
        if(!t.Verified(t.Seed,t.Battle,t.Site,t.Role,_stash)) return false;
        this.m.Refusal="capacity";
        if(!_stash.isResizable() && _stash.getNumberOfEmptySlots()<t.Rows.len()) return false;
        this.m.Refusal="already-in-stash";
        foreach(row in t.Rows) if(this.counts(_stash,row)!=0) return false;
        this.m.Refusal="none";
        return true;
    },
    function writeOnce(_stash)
    {
        if(this.m.State!="READY" || !this.preflight(_stash)) return null;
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
                    this.m.State="FROZEN"; return null;
                }
                tokens.push(row.Token);
            }
            this.m.Receipt={Board=t.Board,Role=t.Role,Tokens=tokens};
            this.m.State="AWAITING_SAVE";
            return {Board=t.Board,Role=t.Role,Tokens=clone tokens};
        }
        catch(e)
        {
            this.m.State="FROZEN"; return null;
        }
    },
    function confirmSaved(_receipt)
    {
        if(this.m.State!="AWAITING_SAVE" || typeof _receipt!="table") return false;
        foreach(k in ["Board","Role","Tokens"]) if(!(k in _receipt)) return false;
        local r=this.m.Receipt;
        if(_receipt.Board!=r.Board || _receipt.Role!=r.Role ||
            typeof _receipt.Tokens!="array" || _receipt.Tokens.len()!=r.Tokens.len()) return false;
        foreach(i,t in r.Tokens) if(_receipt.Tokens[i]!=t) return false;
        this.m.State="DONE";
        return true;
    },
    function abandonUncertainSave()
    {
        if(this.m.State=="AWAITING_SAVE") this.m.State="FROZEN";
    },
    function commit(_stash,_saveWithReceipt)
    {
        if(typeof _saveWithReceipt!="function") return false;
        local receipt=this.writeOnce(_stash);
        if(receipt==null) return false;
        try
        {
            if(_saveWithReceipt(receipt) && this.confirmSaved(receipt)) return true;
        }catch(e){}
        this.abandonUncertainSave();
        return false;
    }
};
