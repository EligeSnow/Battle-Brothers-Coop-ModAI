// Projection for a separate, local market section. Listing rows do not enter
// either stock stash; only a verified native checkout can mutate inventory.
this.coop_market_live_view <- {
    m={Codec=null,Scope=null,Request=null,Screen=null,Shop=null,Town=null,Rev=0,
        Rows=null,Pending=null,Closed=false},
    function attach(_codec,_scope,_request)
    {
        if(this.m.Codec!=null || _codec==null || typeof _scope!="function" ||
            typeof _request!="function") return false;
        this.m.Codec=_codec; this.m.Scope=_scope; this.m.Request=_request;
        return true;
    },
    function current()
    {
        if(this.m.Codec==null || this.m.Closed) return null;
        local pin=this.m.Scope();
        if(typeof pin!="table") return null;
        foreach(k in ["Screen","Shop","Town","Live"]) if(!(k in pin)) return null;
        if(pin.Live!=true || pin.Screen==null || pin.Shop==null ||
            typeof pin.Town!="string" || pin.Town.len()>15) return null;
        return pin;
    },
    function pinSame(_pin)
    {
        local m=this.m;
        return _pin!=null && _pin.Screen==m.Screen && _pin.Shop==m.Shop && _pin.Town==m.Town;
    },
    function shape(_id)
    {
        if(typeof _id!="string" || _id.len()<9 || _id.len()>18 || _id[7]!=58 ||
            (_id.slice(0,7)!="party_A" && _id.slice(0,7)!="party_B")) return false;
        local d=_id.slice(8);
        if(d[0]==48 || d.len()==10 && d>"2147483647") return false;
        foreach(c in d) if(c<48 || c>57) return false;
        return true;
    },
    function replace(_view)
    {
        local m=this.m,p=this.current();
        if(p==null || typeof _view!="table") return false;
        foreach(k in ["Town","Revision","Rows"]) if(!(k in _view)) return false;
        if(_view.Town!=p.Town || typeof _view.Revision!="integer" || _view.Revision<0 ||
            _view.Revision>10000000 || typeof _view.Rows!="array" || _view.Rows.len()>12 ||
            this.pinSame(p) && _view.Revision<=m.Rev || m.Pending!=null && !this.pinSame(p)) return false;
        local rows={}, last=null;
        foreach(row in _view.Rows)
        {
            if(typeof row!="table" || !("ID" in row) || !("Body" in row) ||
                !this.shape(row.ID) || last!=null && row.ID<=last ||
                typeof row.Body!="string" || row.Body.len()>30) return false;
            local item=m.Codec.build(row.Body);
            if(item==null || m.Codec.encode(item)!=row.Body) return false;
            local itemName=item.getName(), quote=item.getBuyPrice();
            if(typeof itemName!="string" || itemName.len()==0 || itemName.len()>120 ||
                (typeof quote!="integer" && typeof quote!="float") || !(quote>=1 && quote<=1000000) ||
                quote!=quote.tointeger()) return false;
            local display={ID=row.ID,Name=itemName,Price=quote.tointeger()};
            rows[row.ID] <- {Display=display,Body=row.Body};
            last=row.ID;
        }
        m.Screen=p.Screen;m.Shop=p.Shop;m.Town=p.Town;m.Rows=rows;m.Rev=_view.Revision;
        return true;
    },
    function rows()
    {
        local m=this.m;
        if(m.Rows==null || !this.pinSame(this.current())) return null;
        local data=[];
        foreach(id,row in m.Rows) data.push(clone row.Display);
        data.sort(@(a,b) a.ID<=>b.ID);
        return {Town=m.Town,Revision=m.Rev,Rows=data,Pending=m.Pending!=null};
    },
    // UI callback uses the exact ID and revision rendered for the shop
    // currently open. Transport acknowledgment never means payment.
    function requestFromUI(_screen,_rev,_id)
    {
        local m=this.m,p=this.current();
        if(m.Rows==null || !this.pinSame(p) || p.Screen!=_screen || _rev!=m.Rev ||
            m.Pending!=null || !this.shape(_id) || !(_id in m.Rows)) return null;
        local row=m.Rows[_id];
        local token=m.Request(m.Town,_id,row.Body);
        if(typeof token!="string" || token.len()<1 || token.len()>24) return null;
        m.Pending={Token=token,ID=_id,Town=m.Town,Body=row.Body};
        return token;
    },
    function settle(_token,_outcome)
    {
        local m=this.m,q=m.Pending;
        if(q==null || q.Token!=_token || m.Closed) return false;
        if(_outcome=="UNCERTAIN")
        {
            m.Closed=true;m.Rows=null;
            return false;
        }
        if(_outcome!="COMMITTED" && _outcome!="VERIFIED_NO_WRITE" && _outcome!="UNAVAILABLE")
            return false;
        if(_outcome=="COMMITTED" && m.Rows!=null && q.ID in m.Rows) delete m.Rows[q.ID];
        m.Pending=null;
        return true;
    },
    function hide()
    {
        local m=this.m;
        m.Rows=null;
        if(m.Pending!=null) m.Closed=true;
        m.Screen=null;m.Shop=null;m.Town=null;m.Rev=0;
    }
};
