// Production-facing lifecycle for explicitly shared, supported real trophies.
// This module neither constructs stock loot nor writes a player's inventory.
// Trusted engine/transport/journal adapters are mandatory dependencies.
this.coop_item_trophy_lifecycle <- {
    m={Root=null,C=null,Active=null,Seen=null,Count=0},
    function configure(_root,_adapters)
    {
        if(this.m.Root!=null || _root==null || typeof _adapters!="table") return false;
        foreach(k in ["Wire","Codec","Victory","Agreement","Driver","Preflight","ReadCommitted","ReadPrior"])
            if(!(k in _adapters)) return false;
        foreach(k in ["Victory","Agreement","Driver","Preflight","ReadCommitted","ReadPrior"])
            if(typeof _adapters[k]!="function") return false;
        if(_adapters.Wire==null || _adapters.Codec==null || !_adapters.Codec.m.Ready) return false;
        this.m.Root=_root; this.m.C=_adapters; this.m.Seen={};
        return true;
    },

    function scope(_root,_state)
    {
        local a=this.m.C;
        if(_root!=this.m.Root || a==null || !("CoopScopedNative" in _root) ||
           _root.CoopScopedNative!=_state || _root.coopNativePeerLink()!="LIVE" || _state==null ||
           !("LocationResult" in _state) || !("Flow" in _state) || !("Role" in _state) ||
           !("Encounter" in _state) || !("Opponent" in _state) || _state.Flow==null ||
           !_state.Flow.m.Closed || typeof _state.Flow.m.Result!="string") return null;
        local seed=_root.coopNativeSessionSeed(), role=_root.coopNativeLocalPartyId();
        if((role!="party_A" && role!="party_B") || role!=_state.Role ||
            !a.Wire.key(seed,_state.Encounter,_state.Opponent) ||
            a.Victory(_root,_state)!=true) return null;
        return {Seed=seed,Battle=_state.Encounter,Site=_state.Opponent,Role=role,
                Victory=_state.Flow.m.Result,Key=seed+":"+_state.Encounter,
                Board=seed+":"+_state.Encounter+":"+_state.Opponent};
    },

    function stockDecision(_root,_state)
    {
        local scope=this.scope(_root,_state);
        if(scope==null || scope.Role!="party_A" || !("NativeLocationLoot" in _state) ||
           _state.NativeLocationLoot==null || _state.NativeLocationLoot.m.ItemsWritten)
            return null;
        local stock=_state.NativeLocationLoot.m.Captured;
        if(typeof stock!="table" || !("Items" in stock) || typeof stock.Items!="array") return null;
        local tag="LTN1;seed="+scope.Seed+";battle="+scope.Battle+";site="+scope.Site+";reason=";
        if(stock.Items.len()==0) return {Body=tag+"empty",Captured=null};
        local c=this.m.C.Codec.capture(stock.Items);
        if(c==null) return {Body=tag+"unsupported",Captured=null};
        local body=this.m.C.Codec.encode(scope.Seed,scope.Battle,scope.Site,c.Rows);
        if(body==null || body.len()>900) return {Body=tag+"unsupported",Captured=null};
        return {Body=body,Captured=c};
    },

    function begin(_root,_state,_decision)
    {
        if(this.m.Active!=null || this.m.Count>=64 || typeof _decision!="string" ||
           _decision.len()>900) return false;
        local scope=this.scope(_root,_state), a=this.m.C;
        if(scope==null || scope.Key in this.m.Seen) return false;
        try { if(a.ReadPrior(scope.Key,scope.Role)!=false) return false; }
        catch(_) { return false; } // unknown durable ledger also refuses
        local host=null;
        if(scope.Role=="party_A")
        {
            host=this.stockDecision(_root,_state);
            if(host==null || host.Body!=_decision) return false;
        }
        local skip="LTN1;seed="+scope.Seed+";battle="+scope.Battle+";site="+scope.Site+";reason=";
        local stockOnly=_decision==skip+"empty" || _decision==skip+"unsupported";
        local rows=stockOnly ? [] : a.Codec.decode(scope.Seed,scope.Battle,scope.Site,_decision);
        if(rows==null || (!stockOnly && (rows.len()<1 || rows.len()>32)) ||
            a.Agreement(_root,_state,clone scope,_decision)!=true) return false;
        this.m.Seen[scope.Key] <- {Status=stockOnly ? "STOCK" : "BOUND",Board=scope.Board,Victory=scope.Victory};
        ++this.m.Count;
        if(stockOnly) return true; // explicit old policy; no synthetic trophies
        local live={Scope=scope,State=_state,Decision=_decision,Rows=rows,Driver=null,Status="OPEN",
                    Ticket=null,Expected=null,Originals=host==null ? null : host.Captured.Objects};
        this.m.Active=live;
        // Factory receives stock objects only on host. No fixture substitution.
        try
        {
            local clientRows=[];
            foreach(row in rows) clientRows.push(clone row);
            local clientHost=host==null ? null : {Rows=clientRows,Objects=clone host.Captured.Objects};
            live.Driver=a.Driver(clone scope,_decision,clientRows,clientHost,this.stageExit.bindenv(this));
            if(live.Driver==null) return this.freeze();
        }
        catch(_) { return this.freeze(); }
        return true;
    },

    function freeze()
    {
        local l=this.m.Active;
        if(l!=null && l.Status!="FROZEN")
        {
            l.Status="FROZEN"; this.m.Seen[l.Scope.Key].Status="FROZEN";
            try { if(l.Driver!=null && "freeze" in l.Driver) l.Driver.freeze(); }
            catch(_) {} // Never re-enter stock or release the frozen board.
        }
        return false;
    },

    function matches(_root,_state,l)
    {
        return l!=null && _root==this.m.Root && l.State==_state &&
            ("CoopScopedNative" in _root) && _root.CoopScopedNative==_state &&
            _root.coopNativePeerLink()=="LIVE" && _root.coopNativeSessionSeed()==l.Scope.Seed &&
            _root.coopNativeLocalPartyId()==l.Scope.Role && _state.Role==l.Scope.Role &&
            _state.Encounter==l.Scope.Battle && _state.Opponent==l.Scope.Site &&
            _state.Flow.m.Closed && _state.Flow.m.Result==l.Scope.Victory;
    },

    function policy(_root,_state)
    {
        if(_root!=this.m.Root || _state==null || !("Encounter" in _state)) return "HOLD";
        local key=_root.coopNativeSessionSeed()+":"+_state.Encounter;
        if(!(key in this.m.Seen)) return "HOLD";
        local recorded=this.m.Seen[key];
        if(recorded.Status=="STOCK")
        {
            local now=this.scope(_root,_state);
            return now!=null && now.Board==recorded.Board && now.Victory==recorded.Victory ? "STOCK" : "HOLD";
        }
        local l=this.m.Active;
        return this.matches(_root,_state,l) && l.Status=="EXIT" ? "SHARED" : "HOLD";
    },

    // The existing stock branch is available only for an explicitly agreed
    // empty/unsupported board, and may be entered just once.
    function takeStockExit(_root,_state)
    {
        if(this.policy(_root,_state)!="STOCK") return false;
        this.m.Seen[_root.coopNativeSessionSeed()+":"+_state.Encounter].Status="STOCK_USED";
        return true;
    }

    // Trusted provider invokes once for the exact phase after both actual
    // player Leave actions. Individual item picks are already authorized and
    // staged, not deposited. Never interpret automatic callbacks as Leave.
    function stageExit(_root,_state,_plans)
    {
        local l=this.m.Active, a=this.m.C;
        if(!this.matches(_root,_state,l) || l.Status!="OPEN" || l.Driver==null ||
            typeof _plans!="array" || _plans.len()>l.Rows.len()) return this.freeze();
        try
        {
            if(l.Driver.confirmedPlayerLeave(_root,_state)!=true) return this.freeze();
            local selected=[], expected=[], seen={}, instances={};
            foreach(plan in _plans)
            {
                if(typeof plan!="table" || !("Token" in plan) || !("Plan" in plan) ||
                    typeof plan.Plan!="table" || !("Serial" in plan.Plan) || !("Object" in plan.Plan) ||
                    plan.Plan.Object==null || typeof plan.Token!="string") return this.freeze();
                local serial=plan.Plan.Serial;
                if(typeof serial!="integer" || serial<1 || serial>l.Rows.len() || serial in seen)
                    return this.freeze();
                local prefix=l.Scope.Board+":"+l.Scope.Role+":"+serial+":";
                local observed=a.Codec.m.Sense(plan.Plan.Object);
                if(plan.Token.find(prefix)!=0 ||
                    !a.Wire.decimal(plan.Token.slice(prefix.len()),"64") ||
                    !a.Codec.matches(observed,l.Rows[serial-1]) || observed.Instance in instances ||
                    (l.Originals!=null && l.Originals[serial-1]!=plan.Plan.Object))
                    return this.freeze();
                seen[serial] <- true; instances[observed.Instance] <- true;
                selected.push({Serial=serial,Object=plan.Plan.Object,Token=plan.Token});
            }
            selected.sort(@(x,y) x.Serial<=>y.Serial);
            foreach(x in selected) expected.push(x.Token);
            local ticket=a.Preflight(_root,_state,clone l.Scope,selected);
            if(ticket==null) return this.freeze();
            l.Ticket=ticket; l.Expected=expected; l.Status="STAGED";
            return true;
        }
        catch(_) { return this.freeze(); }
    },

    function tick(_root,_state)
    {
        local l=this.m.Active;
        if(l==null) return this.policy(_root,_state);
        if(l.Status=="FROZEN") return "HOLD";
        if(!this.matches(_root,_state,l)) {this.freeze();return "HOLD";}
        if(l.Status=="EXIT" || l.Status=="WORLD")
            return l.Status=="EXIT" ? "SHARED" : "HOLD";
        try
        {
            local status=l.Driver.tick(_root,_state);
            if(status=="WAIT") return "HOLD";
            if(status!="READY" || l.Status!="STAGED" ||
                l.Driver.confirmedPlayerLeave(_root,_state)!=true ||
                l.Driver.confirmedHandoffs(_root,_state)!=true)
            {this.freeze();return "HOLD";}
            l.Status="EXIT"; return "SHARED";
        }
        catch(_) {this.freeze();return "HOLD";}
    },

    // Consume on the existing world-return path. When consumed, the caller
    // must use the shared stash transaction, never stock writeOwnerItems.
    function takeWorldTicket(_root,_state)
    {
        local l=this.m.Active;
        if(!this.matches(_root,_state,l) || l.Status!="EXIT" || l.Ticket==null ||
           _root.coopNativeWorldPhase()!="WORLD" || !("Returned" in _state) ||
           !_state.Returned || !_state.Flow.m.Applied)
            return null;
        local ticket=l.Ticket;
        l.Ticket=null; l.Status="WORLD";
        return ticket;
    },

    // ReadCommitted contract: validate actual paired durable receipt/journal
    // and inventory, never accept a queue ACK/memory flag/saveCampaign return.
    // null = not available yet; anything nonmatching = freeze, no retry.
    function retire(_root,_state)
    {
        local l=this.m.Active,a=this.m.C;
        if(l==null || l.Status!="WORLD") return false;
        if(!this.matches(_root,_state,l) || _root.coopNativeWorldPhase()!="WORLD") return this.freeze();
        try
        {
            local r=a.ReadCommitted(clone l.Scope);
            if(r==null) return false;
            if(typeof r!="table") return this.freeze();
            foreach(k in ["Board","Role","Victory","Sequence","Tokens","Paired"])
                if(!(k in r)) return this.freeze();
            if(r.Board!=l.Scope.Board || r.Role!=l.Scope.Role || r.Victory!=l.Scope.Victory ||
                r.Paired!=true || !a.Wire.decimal(r.Sequence,"18446744073709551615") ||
                typeof r.Tokens!="array" || r.Tokens.len()!=l.Expected.len()) return this.freeze();
            foreach(i,token in l.Expected) if(r.Tokens[i]!=token) return this.freeze();
            this.m.Seen[l.Scope.Key].Status="COMMITTED";
            this.m.Active=null;
            return true;
        }
        catch(_) { return this.freeze(); }
    }
};
