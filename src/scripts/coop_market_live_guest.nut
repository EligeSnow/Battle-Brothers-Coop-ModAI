// Guest-side market protocol. No buy is possible from a view alone. The local
// stock callback runs only after a grant exactly matching an explicit action.
this.coop_market_live_guest <- {
    m={Seed=null,Wire=null,Dependency=null,Counter=0,Pending=null,View=null,Frozen=false},
    function setup(_seed,_wire,_dep)
    {
        if(this.m.Seed!=null || _wire==null || _dep==null ||
            !_wire.bounded(_seed,"18446744073709551615")) return false;
        foreach(k in ["placement","canonical","send","acked","applyNative","present","outcome"])
            if(!(k in _dep) || typeof _dep[k]!="function") return false;
        this.m.Seed=_seed;this.m.Wire=_wire;this.m.Dependency=_dep;
        return true;
    },
    function place()
    {
        if(this.m.Seed==null || this.m.Frozen) return null;
        local p=this.m.Dependency.placement();
        if(typeof p!="table" || !("X" in p) || !("Y" in p) ||
            !this.m.Wire.coord(p.X) || !this.m.Wire.coord(p.Y)) return null;
        return p;
    },
    function same(_a,_b)
    {
        return _a.X==_b.X && _a.Y==_b.Y && _a.Request==_b.Request &&
            _a.Seller==_b.Seller && _a.Sale==_b.Sale && _a.Count==_b.Count && _a.Item==_b.Item;
    },
    function saveSend(_op,_value)
    {
        local m=this.m,d=m.Wire.encode(_op,m.Seed,"party_B","party_A",_value);
        if(d==null) return null;
        local rev=m.Dependency.send(d);
        return m.Wire.bounded(rev,"18446744073709551615") ? rev:null;
    },
    function query()
    {
        local m=this.m,p=this.place(),v=m.View;
        if(p==null || m.Pending!=null || m.Counter>=2147483647) return false;
        local rev=v!=null && v.X==p.X && v.Y==p.Y ? v.Revision:0;
        local q={X=p.X,Y=p.Y,Request=++m.Counter,Revision=rev};
        return this.saveSend("QUERY",q)!=null;
    },
    function requestFromUI(_town,_id,_body)
    {
        local m=this.m,p=this.place(),v=m.View;
        if(p==null || v==null || m.Pending!=null || m.Counter>=2147483647 ||
            p.X+","+p.Y!=_town || p.X!=v.X || p.Y!=v.Y ||
            typeof _id!="string" || !m.Dependency.canonical(_body)) return null;
        foreach(row in v.Rows)
        {
            if(row.Seller!="party_A" || row.Seller+":"+row.Sale!=_id || row.Item!=_body) continue;
            local req={X=p.X,Y=p.Y,Request=++m.Counter,Seller=row.Seller,Sale=row.Sale,Count=row.Count,Item=row.Item};
            if(this.saveSend("BUY",req)==null) return null;
            m.Pending={Input=req,Result=null,Sent=null};
            return req.Request.tostring();
        }
        return null;
    },
    function receive(_text)
    {
        local m=this.m;
        if(m.Seed==null || m.Frozen) return false;
        local decoded=m.Wire.read(_text,m.Seed,"party_A","party_B");
        if(decoded==null) return false;
        local p=this.place(), v=decoded.Value;
        if(decoded.Op=="VIEW")
        {
            if(p==null || p.X!=v.X || p.Y!=v.Y) return false;
            local old=m.View;
            if(old!=null && old.X==v.X && old.Y==v.Y && old.Revision>=v.Revision) return false;
            local rows=[];
            foreach(row in v.Rows)
            {
                if(!m.Dependency.canonical(row.Item)) return false;
                if(row.Seller=="party_A") rows.push({ID=row.Seller+":"+row.Sale,Body=row.Item});
            }
            rows.sort(@(a,b) a.ID<=>b.ID);
            if(m.Dependency.present({Town=v.X+","+v.Y,Revision=v.Revision,Rows=rows})!=true)
                return false;
            m.View=v;return true;
        }
        if(decoded.Op=="DISPOSITION")
        {
            if(!("settleSeller" in m.Dependency) || !m.Dependency.canonical(v.Item)) return false;
            return m.Dependency.settleSeller(v.Sale,v.X+","+v.Y,v.Item,v.Request,v.Code)==true;
        }
        if(decoded.Op!="GRANT" || m.Pending==null || !this.same(v,m.Pending.Input)) return false;
        local q=m.Pending;
        if(q.Result!=null) return false;
        if(v.Code=="UNAVAILABLE")
        {
            m.Dependency.outcome(v.Request.tostring(),"UNAVAILABLE");
            m.Pending=null;
            return true;
        }
        local code="VERIFIED_NO_WRITE";
        if(p!=null && p.X==v.X && p.Y==v.Y)
        {
            try {code=m.Dependency.applyNative(v);} catch(_) {code="UNCERTAIN";}
        }
        if(code!="COMMITTED" && code!="VERIFIED_NO_WRITE") code="UNCERTAIN";
        q.Result=clone q.Input;
        q.Result.Code <- code;
        return true;
    },
    function tick()
    {
        local m=this.m, q=m.Pending;
        if(m.Frozen || q==null || q.Result==null) return false;
        if(q.Sent==null)
        {
            q.Sent=this.saveSend("RESULT",q.Result);
            return false;
        }
        local ack=m.Dependency.acked();
        if(!m.Wire.bounded(ack,"18446744073709551615") ||
            (ack.len()==q.Sent.len() ? ack<q.Sent : ack.len()<q.Sent.len())) return false;
        m.Dependency.outcome(q.Input.Request.tostring(),q.Result.Code);
        if(q.Result.Code=="UNCERTAIN") m.Frozen=true;
        m.Pending=null;
        return !m.Frozen;
    },
    function linkLost()
    {
        if(this.m.Pending!=null) this.m.Frozen=true;
    }
};
