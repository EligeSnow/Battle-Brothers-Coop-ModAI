// Local receiver side of a host-reserved co-op purchase. A network delivery
// ACK alone may never call this module. The caller must authenticate the grant.
this.coop_market_native_purchase <- {
    m={ Marker=null, Seen={}, Busy=false, Frozen=false, Reason=null, LiveGate=null },

    function arm(_marker)
    {
        if(this.m.Marker!=null || _marker!="BB-COOP-MARKET-NATIVE-PURCHASE-QA-1") return false;
        this.m.Marker=_marker; this.m.Seen={};
        return true;
    },

    function armLive(_gate)
    {
        if(this.m.Marker!=null || typeof _gate!="function" || _gate()!=true) return false;
        this.m.Marker="LIVE";this.m.LiveGate=_gate;this.m.Seen={};
        return true;
    },

    function indexOf(_stash,_object)
    {
        local index=null, count=0;
        foreach(i,item in _stash.getItems())
            if(item==_object) {index=i; ++count;}
        return {Index=index,Count=count};
    },

    function freeze()
    {
        this.m.Busy=false; this.m.Frozen=true;
        return "UNCERTAIN";
    },

    function apply(_grant,_scope,_codec,_wallet,_buy)
    {
        if(this.m.Marker==null || this.m.Frozen || this.m.Busy || typeof _grant!="table" ||
            typeof _scope!="function" || _codec==null || typeof _wallet!="function" ||
            typeof _buy!="function") return null;
        foreach(f in ["Token","Town","Body","Quote"])
            if(!(f in _grant)) return null;
        if(typeof _grant.Token!="string" || _grant.Token.len()<1 || _grant.Token.len()>100 ||
            typeof _grant.Town!="integer" || _grant.Town<=0 || typeof _grant.Body!="string" ||
            _grant.Body.len()<1 || _grant.Body.len()>256 || typeof _grant.Quote!="integer" ||
            _grant.Quote<=0 || _grant.Quote>1000000) return null;
        if(this.m.LiveGate!=null && this.m.LiveGate()!=true) return null;
        this.m.Reason=null; local token=_grant.Token;
        if(token in this.m.Seen)
        {
            local prior=this.m.Seen[token];
            return prior.Town==_grant.Town && prior.Body==_grant.Body && prior.Quote==_grant.Quote
                ? prior.Outcome : null;
        }
        if(this.m.Seen.len()>=256) return null;
        local pin=null, object=null, funds=null;
        try
        {
            pin=_scope();
            if(typeof pin!="table" || !("Town" in pin) || !("Stock" in pin) || !("Player" in pin) ||
                pin.Town!=_grant.Town || pin.Stock==null || pin.Player==null || pin.Stock==pin.Player)
                return null;
            funds=_wallet();
            if(typeof funds!="integer" && typeof funds!="float") return null;
            object=_codec.build(_grant.Body);
            if(object==null || _codec.encode(object)!=_grant.Body ||
                object.getBuyPrice()!=_grant.Quote ||
                this.indexOf(pin.Stock,object).Count!=0 || this.indexOf(pin.Player,object).Count!=0)
                return null;
        }
        catch(e) {return null;}
        local receipt={Town=_grant.Town,Body=_grant.Body,Quote=_grant.Quote,Outcome=null};
        this.m.Seen[token] <- receipt;
        if(funds<_grant.Quote || !pin.Player.hasEmptySlot())
        {
            receipt.Outcome="VERIFIED_NO_WRITE";
            return receipt.Outcome;
        }
        this.m.Busy=true;
        local result=null, index=null;
        try
        {
            // Stock may grow, unlike the player's inventory. An apparent
            // lack of empty indices is not evidence that the shop is full.
            local stockBefore=clone pin.Stock.getItems();
            index=pin.Stock.add(object);
            local inserted=this.indexOf(pin.Stock,object);
            if(index==null && inserted.Count==0 && _wallet()==funds)
            {
                local current=pin.Stock.getItems();
                if(current.len()!=stockBefore.len()) return this.freeze();
                foreach(i,item in current) if(item!=stockBefore[i]) return this.freeze();
                receipt.Outcome="VERIFIED_NO_WRITE";
                this.m.Reason="shop-cannot-add";
                this.m.Busy=false;
                return receipt.Outcome;
            }
            if(index==null || inserted.Count!=1 || inserted.Index!=index || _wallet()!=funds)
                return this.freeze();
            result=_buy(index);
            local now=_scope(), stocks=this.indexOf(pin.Stock,object), owners=this.indexOf(pin.Player,object);
            if(typeof now!="table" || !("Town" in now) || !("Stock" in now) || !("Player" in now) ||
                now.Town!=pin.Town || now.Stock!=pin.Stock || now.Player!=pin.Player)
                return this.freeze();
            local balance=_wallet();
            if(result!=null && "Result" in result && result.Result==0 &&
                balance==funds-_grant.Quote && owners.Count==1 && stocks.Count==0)
            {
                receipt.Outcome="COMMITTED";
                this.m.Busy=false;
                return receipt.Outcome;
            }
            if(balance==funds && owners.Count==0 && stocks.Count==1 &&
                pin.Stock.removeByIndex(stocks.Index)==object && this.indexOf(pin.Stock,object).Count==0)
            {
                receipt.Outcome="VERIFIED_NO_WRITE";
                this.m.Busy=false;
                return receipt.Outcome;
            }
            return this.freeze();
        }
        catch(e) {return this.freeze();}
    }
};
