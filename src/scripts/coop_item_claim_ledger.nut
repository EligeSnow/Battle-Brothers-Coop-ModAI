// Host-side, in-memory claim ledger for a single authenticated item board.
// No game state is written here; confirmed deposits or confirmed no-write
// failures must be delivered by the caller's authenticated transaction layer.
this.coop_item_claim_ledger <- {
    m={ Board=null, Source=null, Slots=null, Requests=null, Highest=null, Revision=0, Count=0 },

    function arm( _marker, _codec, _seed, _battle, _site, _wire )
    {
        if (this.m.Board!=null || _marker!="BB-COOP-ITEM-CLAIMS-PROTOTYPE-1" || _codec==null) return false;
        local rows=_codec.decode(_seed,_battle,_site,_wire);
        if (rows==null) return false;
        this.m.Board=_seed+":"+_battle+":"+_site;
        this.m.Source=_wire;
        this.m.Slots=[];
        foreach (row in rows) this.m.Slots.push({ Serial=row.Serial, Status="AVAILABLE", Owner=null, Token=null });
        this.m.Requests={party_A={},party_B={}};
        this.m.Highest={party_A=0,party_B=0};
        return true;
    },

    function snapshot()
    {
        if (this.m.Board==null) return null;
        local rows=[];
        foreach (s in this.m.Slots)
            rows.push({Serial=s.Serial,Status=s.Status,Owner=s.Owner});
        return {Board=this.m.Board,Revision=this.m.Revision,Slots=rows};
    },

    function pick( _board, _role, _serial, _nonce, _hasCapacity )
    {
        if (this.m.Board==null || _board!=this.m.Board ||
            (_role!="party_A" && _role!="party_B") || typeof _serial!="integer" ||
            _serial<1 || _serial>this.m.Slots.len() || typeof _nonce!="integer" ||
            _nonce<1 || _nonce>2147483647 || typeof _hasCapacity!="bool") return null;
        local requests=this.m.Requests[_role], found=_nonce in requests ? requests[_nonce] : null;
        if (found!=null) return found.Serial==_serial && found.Capacity==_hasCapacity ? clone found.Pick : null;
        if (_nonce<=this.m.Highest[_role] || this.m.Count>=128) return null;
        this.m.Highest[_role]=_nonce;
        ++this.m.Count;
        local s=this.m.Slots[_serial-1], code=null, token=null;
        if (!_hasCapacity) code="FULL";
        else if (s.Status!="AVAILABLE") code="UNAVAILABLE";
        else
        {
            code="GRANTED";
            token=_board+":"+_role+":"+_serial+":"+_nonce;
            s.Status="RESERVED"; s.Owner=_role; s.Token=token;
            ++this.m.Revision;
        }
        local ack={ Board=_board,Role=_role,Serial=_serial,Nonce=_nonce,Token=token,Code=code,Revision=this.m.Revision };
        requests[_nonce] <- {Serial=_serial,Capacity=_hasCapacity,Pick=ack,Final=null};
        return clone ack;
    },

    function canPrepare( _board, _role, _serial, _token )
    {
        if (this.m.Board==null || _board!=this.m.Board || typeof _serial!="integer" ||
            _serial<1 || _serial>this.m.Slots.len() || typeof _token!="string") return false;
        local s=this.m.Slots[_serial-1];
        return s.Status=="RESERVED" && s.Owner==_role && s.Token==_token;
    },

    function confirm( _board, _role, _nonce, _token, _outcome )
    {
        if (this.m.Board==null || _board!=this.m.Board || (_role!="party_A" && _role!="party_B") ||
            typeof _nonce!="integer" || typeof _token!="string" ||
            (_outcome!="COMMITTED" && _outcome!="VERIFIED_NO_WRITE")) return null;
        local requests=this.m.Requests[_role], r=_nonce in requests ? requests[_nonce] : null;
        if (r==null || r.Pick.Code!="GRANTED" || r.Pick.Token!=_token) return null;
        if (r.Final!=null) return r.Final.Outcome==_outcome ? clone r.Final : null;
        if (!this.canPrepare(_board,_role,r.Serial,_token)) return null;
        local s=this.m.Slots[r.Serial-1];
        if (_outcome=="COMMITTED") s.Status="TAKEN";
        else
        {
            s.Status="AVAILABLE"; s.Owner=null; s.Token=null;
        }
        ++this.m.Revision;
        r.Final={ Board=_board,Role=_role,Serial=r.Serial,Nonce=_nonce,Token=_token,
                  Outcome=_outcome,Revision=this.m.Revision };
        return clone r.Final;
    }
};
