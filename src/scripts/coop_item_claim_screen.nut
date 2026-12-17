// Opt-in adapter for the native tactical result screen. Display objects are
// projections, never the objects given to the final stash by the settlement.
this.coop_item_claim_screen <- {
    m={ Board=null, Role=null, Items=null, List=null, Revision=-1, Pending=null,
        NextNonce=1, Send=null, Leave=null, Open=false, Closed=false, Count=0 },

    function arm(_marker,_board,_role,_objects,_loot,_send,_leave)
    {
        return _marker=="BB-COOP-ITEM-CLAIM-SCREEN-QA-1" &&
            this.armProduction(_board,_role,_objects,_loot,_send,_leave);
    },

    function armProduction(_board,_role,_objects,_loot,_send,_leave)
    {
        if (this.m.Board!=null ||
            typeof _board!="string" || _board.len()<3 || _board.len()>80 ||
            (_role!="party_A" && _role!="party_B") || typeof _objects!="array" ||
            _objects.len()<1 || _objects.len()>32 || _loot==null ||
            typeof _send!="function" || typeof _leave!="function") return false;
        local seen={};
        foreach (item in _objects)
        {
            if (item==null) return false;
            local id=""+item.getInstanceID();
            if (id in seen) return false;
            seen[id] <- true;
        }
        this.m.Board=_board; this.m.Role=_role; this.m.Items=clone _objects;
        this.m.List=_loot; this.m.Send=_send; this.m.Leave=_leave;
        return true;
    },

    // Caller must deliver only the authenticated host snapshot. Indices never
    // compact: an in-flight drag from an old row cannot select another item.
    function showSnapshot(_view)
    {
        if (this.m.Board==null || this.m.Closed || typeof _view!="table") return false;
        foreach (key in ["Board","Revision","Slots"]) if (!(key in _view)) return false;
        if (_view.Board!=this.m.Board || typeof _view.Revision!="integer" ||
            _view.Revision<=this.m.Revision || typeof _view.Slots!="array" ||
            _view.Slots.len()!=this.m.Items.len()) return false;
        local out=[];
        foreach (i,row in _view.Slots)
        {
            if (typeof row!="table" || !("Serial" in row) || !("Status" in row) ||
                !("Owner" in row) || row.Serial!=i+1) return false;
            if (row.Status=="AVAILABLE" && row.Owner==null) out.push(this.m.Items[i]);
            else if ((row.Status=="RESERVED" || row.Status=="TAKEN") &&
                (row.Owner=="party_A" || row.Owner=="party_B")) out.push(null);
            else return false;
        }
        // Never call sort or shrink on this display-only native container.
        this.m.List.assign(out);
        this.m.Revision=_view.Revision;
        this.m.Open=true;
        return true;
    },

    // Invoked exclusively for a stock found-loot -> stash gesture. This only
    // queues an intent; there is no native insertion on click or timeout.
    function swap(_data,_stash)
    {
        if (!this.m.Open || this.m.Closed || this.m.Pending!=null || this.m.Count>=64 ||
            typeof _data!="array" || _data.len()!=4 || _stash==null ||
            _data[1]!="tactical-combat-result-screen.found-loot" ||
            _data[3]!="tactical-combat-result-screen.stash") return "BLOCKED";
        local idx=_data[0], dest=_data[2];
        if (typeof idx!="integer" || idx<0 || idx>=this.m.Items.len()) return "BLOCKED";
        local row=this.m.List.getItemAtIndex(idx);
        if (row==null || row.item==null || row.item!=this.m.Items[idx]) return "BLOCKED";
        if (!_stash.hasEmptySlot()) return "FULL";
        if (dest!=null)
        {
            if (typeof dest!="integer" || dest<0) return "BLOCKED";
            local target=_stash.getItemAtIndex(dest);
            if (target==null || target.item!=null) return "BLOCKED";
        }
        local request={Board=this.m.Board,Role=this.m.Role,Serial=idx+1,Nonce=this.m.NextNonce};
        ++this.m.NextNonce; ++this.m.Count;
        this.m.Pending=request;
        // Ambiguous throws/returns do not release an in-flight write.
        try { this.m.Send(clone request); }
        catch(_) {}
        return "PENDING";
    },

    // No action on GRANTED; stay pending until authoritative final receipt,
    // with an equally recent snapshot already presented by the caller.
    function hostFinal(_final)
    {
        local p=this.m.Pending;
        if (p==null || typeof _final!="table" || this.m.Closed) return false;
        foreach (key in ["Board","Role","Serial","Nonce","Revision","Code","Token"])
            if (!(key in _final)) return false;
        if (_final.Board!=p.Board || _final.Role!=p.Role || _final.Serial!=p.Serial ||
            _final.Nonce!=p.Nonce || typeof _final.Revision!="integer" || _final.Revision<0 ||
            _final.Revision>this.m.Revision) return false;
        if (_final.Code=="COMMITTED" || _final.Code=="VERIFIED_NO_WRITE")
        {
            if (_final.Token!=p.Board+":"+p.Role+":"+p.Serial+":"+p.Nonce) return false;
        }
        else if ((_final.Code!="FULL" && _final.Code!="UNAVAILABLE") || _final.Token!=null)
            return false;
        this.m.Pending=null;
        return true;
    },

    function requestLeave()
    {
        if (!this.m.Open || this.m.Closed || this.m.Pending!=null) return false;
        this.m.Closed=true;
        this.m.Leave();
        return true;
    }
};
