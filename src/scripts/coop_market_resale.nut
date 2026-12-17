// Host-side sale ledger. A listing represents one completed native player sale.
// No game writes and no automatic restock on an uncertain purchase outcome.
this.coop_market_resale <- {
    m={Session=null,Listings=null,Sales=null,Requests=null,Highest=null,Revision=0},
    function arm(_session)
    {
        if(this.m.Session!=null || typeof _session!="string" || _session.len()<1 || _session.len()>20) return false;
        foreach(c in _session) if(c<48 || c>57) return false;
        this.m.Session=_session;
        this.m.Listings={}; this.m.Sales={party_A={},party_B={}};
        this.m.Requests={party_A={},party_B={}}; this.m.Highest={party_A=0,party_B=0};
        return true;
    },
    function role(_r) { return _r=="party_A" || _r=="party_B"; },
    function serial(_n) { return typeof _n=="integer" && _n>0 && _n<=2147483647; },
    function town(_id) { return this.serial(_id); },
    // _body is canonical output from the local bounded item codec, not a script path.
    // The adapter must retain the original sale object until the handoff settles.
    function recordSale(_session,_role,_sale,_town,_body)
    {
        if(this.m.Session==null || _session!=this.m.Session || !this.role(_role) ||
            !this.serial(_sale) || !this.town(_town) || typeof _body!="string" ||
            _body.len()<1 || _body.len()>256) return null;
        local sales=this.m.Sales[_role];
        if(_sale in sales)
        {
            local prior=this.m.Listings[sales[_sale]];
            return prior.Town==_town && prior.Body==_body ? prior.ID : null;
        }
        if(this.m.Listings.len()>=1024) return null;
        local id=_role+":"+_sale;
        this.m.Listings[id] <- {ID=id, Seller=_role, Town=_town, Body=_body,
                                Status="LISTED", Buyer=null, Nonce=null};
        sales[_sale] <- id;
        ++this.m.Revision;
        return id;
    },
    function view(_session,_town)
    {
        if(this.m.Session==null || _session!=this.m.Session || !this.town(_town)) return null;
        local rows=[];
        foreach(id,item in this.m.Listings)
            if(item.Town==_town && item.Status=="LISTED")
                rows.push({ID=id,Seller=item.Seller,Body=item.Body});
        rows.sort(@(a,b) a.ID<=>b.ID);
        return {Revision=this.m.Revision,Rows=rows};
    },
    function buy(_session,_role,_nonce,_town,_id,_body)
    {
        if(this.m.Session==null || _session!=this.m.Session || !this.role(_role) ||
            !this.serial(_nonce) || !this.town(_town) || typeof _id!="string" ||
            _id.len()>24 || typeof _body!="string" || _body.len()>256) return null;
        local requests=this.m.Requests[_role];
        if(_nonce in requests)
        {
            local r=requests[_nonce];
            return r.ID==_id && r.Town==_town && r.Body==_body ? (r.Outcome==null ? r.Code : r.Outcome) : null;
        }
        if(_nonce<=this.m.Highest[_role] || requests.len()>=2048) return null;
        this.m.Highest[_role]=_nonce;
        local item=_id in this.m.Listings ? this.m.Listings[_id] : null;
        local code="UNAVAILABLE";
        if(item!=null && item.Town==_town && item.Body==_body && item.Status=="LISTED")
        {
            item.Status="RESERVED"; item.Buyer=_role; item.Nonce=_nonce;
            ++this.m.Revision; code="GRANTED";
        }
        requests[_nonce] <- {ID=_id,Town=_town,Body=_body,Code=code,Outcome=null};
        return code;
    },
    function settle(_session,_role,_nonce,_outcome)
    {
        if(this.m.Session==null || _session!=this.m.Session || !this.role(_role) ||
            !this.serial(_nonce) || (_outcome!="COMMITTED" && _outcome!="VERIFIED_NO_WRITE")) return false;
        local requests=this.m.Requests[_role];
        if(!(_nonce in requests)) return false;
        local r=requests[_nonce];
        if(r.Code!="GRANTED") return false;
        if(r.Outcome!=null) return r.Outcome==_outcome;
        local item=this.m.Listings[r.ID];
        if(item.Status!="RESERVED" || item.Buyer!=_role || item.Nonce!=_nonce) return false;
        item.Status=_outcome=="COMMITTED" ? "SOLD" : "LISTED";
        item.Buyer=null; item.Nonce=null; r.Outcome=_outcome;
        ++this.m.Revision;
        return true;
    }
};
