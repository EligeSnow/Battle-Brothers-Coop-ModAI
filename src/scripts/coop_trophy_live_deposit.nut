// Commits one already acknowledged shared trophy plan into the actual
// owning world stash, then records exact slot receipts before native save.
this.coop_trophy_live_deposit <- {
    m={Root=null,StateRef=null,Runtime=null,Stash=null,Flags=null,State="OFF",Refusal="none",Receipt=null},
    function prime(_root,_state,_runtime,_stash,_flags)
    {
        local m=this.m;
        if(m.State!="OFF" || _root==null || _state==null || _runtime==null || _stash==null || _flags==null ||
            _runtime.m.Life.m.Active==null || _runtime.m.Life.m.Active.Status!="EXIT") return false;
        m.Root=_root;m.StateRef=_state;m.Runtime=_runtime;m.Stash=_stash;m.Flags=_flags;
        m.State="READY";
        if(!this.preflight(_stash)){m.State="FROZEN";return false;}
        return true;
    },
    function preflight(_stash)
    {
        local m=this.m;
        m.Refusal="scope";
        if(m.Stash!=_stash || m.State!="READY" || !m.Runtime.confirmed(m.Root,m.StateRef)) return false;
        local l=m.Runtime.m.Life.m.Active;
        if(l==null || l.Status!="EXIT" || l.Ticket==null) return false;
        local rows=l.Ticket.Rows, codec=m.Runtime.m.Codec;
        m.Refusal="capacity";
        if(!_stash.isResizable() && _stash.getNumberOfEmptySlots()<rows.len()) return false;
        m.Refusal="existing";
        foreach(row in rows)
        {
            if(row.Object==null || !codec.matches(codec.m.Sense(row.Object),row.Row)) return false;
            foreach(o in _stash.getItems()) if(o==row.Object) return false;
        }
        m.Refusal="none";return true;
    },
    function writeOnce(_stash,_sequence)
    {
        local m=this.m, r=m.Runtime;
        if(!this.preflight(_stash)) return null;
        local ticket=r.m.Life.takeWorldTicket(m.Root,m.StateRef);
        if(ticket==null) return null;
        m.State="WRITING";
        local receipt=this.new("scripts/coop_item_trophy_receipt"), self=this;
        local world=function(scope,seq,flags,stash){
            local a=self.m;
            return scope.Board==ticket.Scope.Board && scope.Victory==ticket.Scope.Victory &&
                scope.Role==ticket.Scope.Role && seq==_sequence && a.Flags==flags &&
                a.Stash==stash && a.Runtime.confirmed(a.Root,a.StateRef) &&
                a.Root.coopNativeWorldPhase()=="WORLD" && a.StateRef.Returned && a.StateRef.Flow.m.Applied;
        };
        try
        {
            if(!receipt.configure(r.m.Commands,r.m.Codec,world,r.m.Journal.readDiskPair.bindenv(r.m.Journal)) ||
                !receipt.prepare(ticket.Scope,_sequence,m.Flags,_stash,ticket.Rows))
            {m.State="FROZEN";return null;}
            local tokens=[];
            foreach(row in ticket.Rows)
            {
                if(_stash.add(row.Object)==null){m.State="FROZEN";return null;}
                tokens.push(row.Token);
            }
            if(!receipt.recordDeposited()){m.State="FROZEN";return null;}
            m.Receipt=receipt;m.State="AWAITING_SAVE";
            return {Board=ticket.Scope.Board,Role=ticket.Scope.Role,Tokens=tokens};
        }
        catch(_){m.State="FROZEN";return null;}
    }
};
