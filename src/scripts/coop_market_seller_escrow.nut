// Holds an original native sale out of the ordinary shop while it is a
// shared listing. This never changes the seller's payout or buyer's wallet.
this.coop_market_seller_escrow <- {
    m={Entries=null,Codec=null,Role=null},
    function arm(_role,_codec)
    {
        if(this.m.Entries!=null || (_role!="party_A" && _role!="party_B") || _codec==null) return false;
        this.m.Entries={};this.m.Codec=_codec;this.m.Role=_role;
        return true;
    },
    // Inventory object references are never serialized. A real sale still
    // listed reconstructs an off-inventory escrow object at verified resume.
    function checkpoint(_role)
    {
        if(this.m.Entries==null || _role!=this.m.Role) return null;
        local rows=[];
        foreach(id,e in this.m.Entries)
        {
            if(e.State=="HELD" || e.State=="RESERVED" ||
                ["LISTED","SOLD","RETURNED","UNCERTAIN"].find(e.State)==null) return null;
            rows.push({Sale=id,Town=e.Town,Item=e.Body,Status=e.State,
                LastHostRequest="LastHostRequest" in e ? e.LastHostRequest:0});
        }
        rows.sort(@(a,b) a.Sale<=>b.Sale);
        return rows;
    },
    function restoreCheckpoint(_role,_rows,_wire,_townStock)
    {
        local m=this.m;
        if(m.Entries==null || m.Entries.len()!=0 || _role!=m.Role || typeof _rows!="array" ||
           _rows.len()>1024 || _wire==null || typeof _townStock!="function") return false;
        local restored={}, previous=0;
        foreach(r in _rows)
        {
            if(!_wire.exact(r,["Sale","Town","Item","Status","LastHostRequest"]) ||
                !_wire.serial(r.Sale) || r.Sale<=previous || typeof r.Town!="string" ||
                _wire.item(r.Item)==null || ["LISTED","SOLD","RETURNED","UNCERTAIN"].find(r.Status)==null ||
                typeof r.LastHostRequest!="integer" || r.LastHostRequest<0 || r.LastHostRequest>2147483647)
                return false;
            local shop=_townStock(r.Town), item=null;
            if(shop==null) return false;
            if(r.Status=="LISTED")
            {
                item=m.Codec.build(r.Item);
                if(item==null || m.Codec.encode(item)!=r.Item || this.index(shop,item).Count!=0)
                    return false;
            }
            restored[r.Sale] <- {Town=r.Town,Stock=shop,Original=item,Body=r.Item,State=r.Status,
                Buyer=null,Request=null,LastHostRequest=r.LastHostRequest};
            previous=r.Sale;
        }
        m.Entries=restored;
        return true;
    },
    function index(_stock,_original)
    {
        local n=0, where=null;
        foreach(i,o in _stock.getItems()) if(o==_original) {++n;where=i;}
        return {Index=where,Count=n};
    },
    function holdObservedSale(_sale,_town,_stock,_object,_body)
    {
        local m=this.m;
        if(m.Entries==null || typeof _sale!="integer" || _sale<=0 || _sale>2147483647 ||
            typeof _town!="string" || _town.len()>15 || _stock==null || _object==null ||
            typeof _body!="string" || _body.len()>30 || m.Codec.encode(_object)!=_body) return false;
        if(_sale in m.Entries)
        {
            local prior=m.Entries[_sale];
            return prior.Town==_town && prior.Original==_object && prior.Body==_body && prior.State=="HELD";
        }
        if(m.Entries.len()>=1024) return false;
        local initial=this.index(_stock,_object);
        if(initial.Count!=1) return false;
        local entry={Town=_town,Stock=_stock,Original=_object,Body=_body,State="UNCERTAIN",Buyer=null,Request=null};
        m.Entries[_sale] <- entry;
        try
        {
            if(_stock.removeByIndex(initial.Index)!=_object || this.index(_stock,_object).Count!=0)
                return false;
        }
        catch(_){return false;}
        entry.State="HELD";
        return true;
    },
    function markPublished(_sale)
    {
        if(this.m.Entries==null || !(_sale in this.m.Entries)) return false;
        local e=this.m.Entries[_sale];
        if(e.State!="HELD") return false;
        e.State="LISTED";
        return true;
    },
    // Safe rollback only before the offer was published. A modern stock can
    // resize; never assume hasEmptySlot means it cannot accept this object.
    function putBackUnpublished(_sale)
    {
        if(this.m.Entries==null || !(_sale in this.m.Entries)) return false;
        local e=this.m.Entries[_sale];
        if(e.State!="HELD" || this.index(e.Stock,e.Original).Count!=0) return false;
        e.State="UNCERTAIN";
        try
        {
            local i=e.Stock.add(e.Original), check=this.index(e.Stock,e.Original);
            if(i==null || check.Count!=1 || check.Index!=i) return false;
        }
        catch(_){return false;}
        e.State="RETURNED";
        return true;
    },
    function reserve(_sale,_town,_body,_buyer,_request)
    {
        local m=this.m;
        if(m.Entries==null || !(_sale in m.Entries) || (_buyer!="party_A" && _buyer!="party_B") ||
            _buyer==m.Role || typeof _request!="integer" || _request<1 || _request>2147483647) return false;
        local e=m.Entries[_sale];
        if(e.Town!=_town || e.Body!=_body) return false;
        if(e.State=="RESERVED") return e.Buyer==_buyer && e.Request==_request;
        if(e.State!="LISTED" || e.Original==null || this.index(e.Stock,e.Original).Count!=0 ||
            m.Codec.encode(e.Original)!=e.Body) return false;
        e.Buyer=_buyer;e.Request=_request;e.State="RESERVED";
        return true;
    },
    // Guest receives only authenticated host disposition for its own sale.
    // The original has been held since before publication, not edited by UI.
    function hostDisposition(_sale,_town,_body,_request,_code)
    {
        if(this.m.Role!="party_B" || this.m.Entries==null || !(_sale in this.m.Entries)) return false;
        local e=this.m.Entries[_sale];
        if(e.Town!=_town || e.Body!=_body) return false;
        if(e.State=="SOLD") return this.settle(_sale,"party_A",_request,_code);
        if(_code!="COMMITTED" && _code!="VERIFIED_NO_WRITE" && _code!="UNCERTAIN") return false;
        if(typeof _request!="integer" || _request<1 ||
           "LastHostRequest" in e && _request<=e.LastHostRequest) return false;
        if(!this.reserve(_sale,_town,_body,"party_A",_request)) return false;
        if("LastHostRequest" in e) e.LastHostRequest=_request;
        else e.LastHostRequest <- _request;
        return this.settle(_sale,"party_A",_request,_code);
    },
    function settle(_sale,_buyer,_request,_result)
    {
        if(this.m.Entries==null || !(_sale in this.m.Entries)) return false;
        local e=this.m.Entries[_sale];
        if(e.Buyer!=_buyer || e.Request!=_request) return false;
        if(e.State=="SOLD") return _result=="COMMITTED";
        if(e.State!="RESERVED") return false;
        if(_result=="UNCERTAIN"){e.State="UNCERTAIN";return false;}
        if(_result=="COMMITTED")
        {
            e.State="SOLD";e.Original=null;return true;
        }
        if(_result!="VERIFIED_NO_WRITE") return false;
        e.State="LISTED";e.Buyer=null;e.Request=null;
        return true;
    }
};
