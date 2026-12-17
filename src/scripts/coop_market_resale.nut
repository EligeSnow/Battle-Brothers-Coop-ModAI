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
    function tilePart(_s)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>7) return false;
        local neg=_s[0]==45, d=neg ? _s.slice(1):_s;
        if(d.len()<1 || d.len()>6 || d[0]==48 && (neg || d.len()>1)) return false;
        foreach(c in d) if(c<48 || c>57) return false;
        return true;
    },
    function stableTown(_key)
    {
        if(typeof _key!="string" || _key.len()>15) return false;
        local comma=_key.find(",");
        return comma!=null && this.tilePart(_key.slice(0,comma)) && this.tilePart(_key.slice(comma+1));
    },
    // Legacy standalone tests also use a local numeric town. The network
    // coordinator must accept only stable tiles on its wire.
    function town(_id) { return this.serial(_id) || this.stableTown(_id); },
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
    // Persist ledger decisions, never engine object pointers or permission
    // to repeat a purchase. Sold identities and request high-water survive.
    function checkpoint(_session)
    {
        if(this.m.Session==null || _session!=this.m.Session) return null;
        local rows=[];
        foreach(id,item in this.m.Listings)
            rows.push({ID=id,Town=item.Town,Body=item.Body,Status=item.Status,
                Buyer=item.Buyer,Nonce=item.Nonce});
        rows.sort(@(a,b) a.ID<=>b.ID);
        return {Version=1,Session=_session,Revision=this.m.Revision,
            A=this.m.Highest.party_A,B=this.m.Highest.party_B,Rows=rows};
    },

    // Use only an independently validated joint checkpoint from disk, never a
    // peer's snapshot. Restore on a new ledger or leave this ledger untouched.
    // Reservations from before a crash cannot be listed or executed again.
    function restoreCheckpoint(_session,_value,_canonical)
    {
        if(this.m.Session!=null || typeof _value!="table" || typeof _canonical!="function" ||
            typeof _session!="string" || _session.len()<1 || _session.len()>20 || _session=="0" ||
            (_session.len()>1 && _session[0]==48)) return false;
        foreach(c in _session) if(c<48 || c>57) return false;
        foreach(k in ["Version","Session","Revision","A","B","Rows"]) if(!(k in _value)) return false;
        local v=_value;
        if(v.Version!=1 || v.Session!=_session || typeof v.Revision!="integer" ||
            v.Revision<0 || v.Revision>10000000 || typeof v.A!="integer" || v.A<0 ||
            v.A>2147483647 || typeof v.B!="integer" || v.B<0 || v.B>2147483647 ||
            typeof v.Rows!="array" || v.Rows.len()>1024 || v.Revision<v.Rows.len()) return false;
        local listings={}, sales={party_A={},party_B={}}, holds={party_A={},party_B={}},
            highest={party_A=v.A,party_B=v.B}, previous=null;
        foreach(row in v.Rows)
        {
            if(typeof row!="table") return false;
            foreach(k in ["ID","Town","Body","Status","Buyer","Nonce"]) if(!(k in row)) return false;
            if(typeof row.ID!="string" || row.ID.len()<9 || row.ID.len()>18 ||
                row.ID[7]!=58 || previous!=null && previous>=row.ID ||
                !this.town(row.Town) || typeof row.Body!="string" || row.Body.len()<1 ||
                row.Body.len()>256 || ["LISTED","SOLD","RESERVED","HELD"].find(row.Status)==null)
                return false;
            local owner=row.ID.slice(0,7), digits=row.ID.slice(8);
            if(!this.role(owner) || digits.len()>10 || digits[0]==48 ||
                (digits.len()==10 && digits>"2147483647")) return false;
            foreach(c in digits) if(c<48 || c>57) return false;
            try {if(_canonical(row.Body)!=true) return false;}
            catch(_) {return false;}
            local blocked=row.Status=="RESERVED" || row.Status=="HELD";
            if(blocked)
            {
                if(!this.role(row.Buyer) || !this.serial(row.Nonce) ||
                    row.Nonce>highest[row.Buyer] || row.Nonce in holds[row.Buyer]) return false;
                holds[row.Buyer][row.Nonce] <- true;
            }
            else if(row.Buyer!=null || row.Nonce!=null) return false;
            local sale=digits.tointeger();
            listings[row.ID] <- {ID=row.ID,Seller=owner,Town=row.Town,Body=row.Body,
                Status=blocked ? "HELD" : row.Status,Buyer=row.Buyer,Nonce=row.Nonce};
            sales[owner][sale] <- row.ID;
            previous=row.ID;
        }
        this.m.Session=_session;
        this.m.Revision=v.Revision;
        this.m.Listings=listings;
        this.m.Sales=sales;
        this.m.Requests={party_A={},party_B={}};
        this.m.Highest=highest;
        return true;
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
