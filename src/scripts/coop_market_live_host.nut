// Host-side protocol coordinator. Authenticated peer records are canonical
// messages, not evidence that a native callback wrote money or an object.
this.coop_market_live_host <- {
    m={Seed=null,Wire=null,Ledger=null,Dependency=null,Reply=null,Pending=null,LastQuery=0,LocalRequest=0,Frozen=false},
    function setup(_seed,_wire,_ledger,_dep)
    {
        if(this.m.Seed!=null || _wire==null || _ledger==null || _dep==null ||
            !_wire.bounded(_seed,"18446744073709551615")) return false;
        foreach(k in ["isInTown","canonical","reserveSeller","finalizeSeller","send"])
            if(!(k in _dep) || typeof _dep[k]!="function") return false;
        if(_ledger.m.Session==null && !_ledger.arm(_seed) || _ledger.m.Session!=_seed) return false;
        this.m.Seed=_seed;this.m.Wire=_wire;this.m.Ledger=_ledger;this.m.Dependency=_dep;
        return true;
    },
    function localSale(_town,_sale,_body)
    {
        local m=this.m;
        if(m.Seed==null || m.Frozen || !m.Ledger.stableTown(_town) || !m.Dependency.canonical(_body)) return null;
        return m.Ledger.recordSale(m.Seed,"party_A",_sale,_town,_body);
    },
    function localRows(_town)
    {
        local m=this.m;
        if(m.Seed==null || m.Frozen || !m.Ledger.stableTown(_town)) return null;
        local p=m.Wire.split(_town,44);
        if(!m.Dependency.isInTown("party_A",m.Wire.signed(p[0]),m.Wire.signed(p[1]))) return null;
        local value=m.Ledger.view(m.Seed,_town), rows=[];
        if(value==null) return null;
        foreach(r in value.Rows)
            if(r.Seller=="party_B" && m.Dependency.canonical(r.Body)) rows.push({ID=r.ID,Body=r.Body});
        if(rows.len()>12) rows.resize(12);
        return {Town=_town,Revision=value.Revision,Rows=rows};
    },
    function localBuyFromUI(_town,_id,_body)
    {
        local m=this.m;
        if(m.Seed==null || m.Frozen || m.Reply!=null || m.Pending!=null ||
           !("applyNative" in m.Dependency) || !m.Ledger.stableTown(_town) ||
           typeof _id!="string" || _id.find("party_B:")!=0 || !m.Dependency.canonical(_body)) return null;
        local p=m.Wire.split(_town,44), x=m.Wire.signed(p[0]), y=m.Wire.signed(p[1]),
            sale=m.Wire.number(_id.slice(8),"2147483647");
        if(sale==null || !m.Dependency.isInTown("party_A",x,y)) return null;
        if(m.LocalRequest<m.Ledger.m.Highest.party_A) m.LocalRequest=m.Ledger.m.Highest.party_A;
        if(m.LocalRequest>=2147483647) return null;
        local token=++m.LocalRequest;
        local v={X=x,Y=y,Request=token,Seller="party_B",Sale=sale,Count=1,Item=_body};
        if(m.Ledger.buy(m.Seed,"party_A",token,_town,_id,_body)!="GRANTED") return null;
        local code="UNCERTAIN";
        try{code=m.Dependency.applyNative(v);}catch(_){}
        if(code!="VERIFIED_NO_WRITE" && code!="COMMITTED") code="UNCERTAIN";
        if(code!="UNCERTAIN" && !m.Ledger.settle(m.Seed,"party_A",token,code)) code="UNCERTAIN";
        v.Code <- code;
        if(!this.response("DISPOSITION",v)) m.Frozen=true;
        return {Token=token.tostring(),Outcome=code};
    },
    function same(_a,_b)
    {
        return _a.X==_b.X && _a.Y==_b.Y && _a.Request==_b.Request &&
            _a.Seller==_b.Seller && _a.Sale==_b.Sale && _a.Count==_b.Count && _a.Item==_b.Item;
    },
    function response(_op,_value)
    {
        local m=this.m;
        if(m.Reply!=null) return false;
        local doc=m.Wire.encode(_op,m.Seed,"party_A","party_B",_value);
        if(doc==null) return false;
        m.Reply={Op=_op,Doc=doc,Value=clone _value};
        return true;
    },
    function flush()
    {
        local m=this.m, reply=m.Reply;
        if(m.Frozen || reply==null) return false;
        if(!m.Dependency.send(reply.Doc)) return false;
        if(reply.Op=="GRANT" && reply.Value.Code=="GRANTED")
        {
            if(m.Pending==null || !this.same(reply.Value,m.Pending.Input)) {m.Frozen=true;return false;}
            m.Pending.Sent=true;
        }
        m.Reply=null;
        return true;
    },
    function query(_town,_q)
    {
        local m=this.m;
        if(_q.Request<=m.LastQuery) return false;
        local v=m.Ledger.view(m.Seed,_town);
        if(v==null) return false;
        local rows=[];
        foreach(r in v.Rows)
        {
            local sep=r.ID.find(":");
            if(sep==null || !m.Dependency.canonical(r.Body)) return false;
            rows.push({Seller=r.Seller,Sale=r.ID.slice(sep+1).tointeger(),Count=1,Item=r.Body});
        }
        rows.sort(@(a,b) a.Seller==b.Seller ? a.Sale<=>b.Sale:a.Seller<=>b.Seller);
        if(rows.len()>12) rows.resize(12);
        if(!this.response("VIEW",{X=_q.X,Y=_q.Y,Revision=v.Revision,Rows=rows})) return false;
        m.LastQuery=_q.Request;
        return true;
    },
    function receive(_doc)
    {
        local m=this.m;
        if(m.Seed==null || m.Frozen || m.Reply!=null) return false;
        local message=m.Wire.read(_doc,m.Seed,"party_B","party_A");
        if(message==null) return false;
        local v=message.Value,town=v.X+","+v.Y;
        if(!m.Ledger.stableTown(town)) return false;
        if(message.Op!="RESULT" && !m.Dependency.isInTown("party_B",v.X,v.Y)) return false;
        if(message.Op=="QUERY") return this.query(town,v);
        if(!("Item" in v) || !m.Dependency.canonical(v.Item)) return false;
        if(message.Op=="SALE")
            return m.Ledger.recordSale(m.Seed,"party_B",v.Sale,town,v.Item)!=null;
        if(message.Op=="BUY")
        {
            if(m.Pending!=null) return false;
            local id=v.Seller+":"+v.Sale,
                result=m.Ledger.buy(m.Seed,"party_B",v.Request,town,id,v.Item);
            if(result==null) return false;
            if(result=="GRANTED" &&
                m.Dependency.reserveSeller(v.Sale,town,v.Item,"party_B",v.Request)!=true)
            {
                if(!m.Ledger.settle(m.Seed,"party_B",v.Request,"VERIFIED_NO_WRITE"))
                {m.Frozen=true;return false;}
                result="UNAVAILABLE";
            }
            if(result=="GRANTED") m.Pending={Input=clone v,Sent=false};
            local answer=clone v;
            answer.Code <- result=="GRANTED" ? "GRANTED":"UNAVAILABLE";
            if(!this.response("GRANT",answer))
            {
                if(m.Pending!=null) m.Frozen=true;
                return false;
            }
            return true;
        }
        if(message.Op=="RESULT")
        {
            local q=m.Pending;
            if(q==null || !q.Sent || !this.same(v,q.Input)) return false;
            if(v.Code=="UNCERTAIN")
            {
                m.Dependency.finalizeSeller(v.Sale,"party_B",v.Request,v.Code);
                m.Frozen=true;return false;
            }
            if(m.Dependency.finalizeSeller(v.Sale,"party_B",v.Request,v.Code)!=true ||
                !m.Ledger.settle(m.Seed,"party_B",v.Request,v.Code)) {m.Frozen=true;return false;}
            m.Pending=null;
            return true;
        }
        return false;
    },
    function linkLost()
    {
        if(this.m.Pending!=null) this.m.Frozen=true;
    }
};
