// Source-only observation of the vanilla town marketplace sale callback.
// Does not alter UI, transport, stash, prices or the callback's return value.
this.coop_market_sale_observer <- {
    m={ Screen=null, Scope=null, Fingerprint=null, Emit=null, Busy=false },

    function attach(_screen,_scope,_fingerprint,_emit)
    {
        if(this.m.Screen!=null || _screen==null || typeof _scope!="function" ||
            typeof _fingerprint!="function" || typeof _emit!="function") return false;
        this.m.Screen=_screen;
        this.m.Scope=_scope;
        this.m.Fingerprint=_fingerprint;
        this.m.Emit=_emit;
        return true;
    },
    function count(_stash,_original)
    {
        local n=0;
        foreach(item in _stash.getItems()) if(item==_original) ++n;
        return n;
    },
    function capture(_args,_player,_gold)
    {
        if(typeof _args!="array" || _args.len()!=4 || _player==null ||
            typeof _args[0]!="integer" || _args[0]<0 || _args[0]>=_player.getCapacity() ||
            _args[1]!="world-town-screen-shop-dialog-module.stash" || _args[2]!=null ||
            _args[3]!="world-town-screen-shop-dialog-module.shop") return null;
        local pin=this.m.Scope(this.m.Screen);
        if(typeof pin!="table" || !("Town" in pin) || !("Stock" in pin) || pin.Stock==null || pin.Stock==_player ||
            typeof pin.Town!="integer" || pin.Town<=0) return null;
        local slot=_player.getItemAtIndex(_args[0]);
        local original=slot==null ? null : slot.item;
        if(original==null || this.count(_player,original)!=1 || this.count(pin.Stock,original)!=0) return null;
        local body=this.m.Fingerprint(original), price=original.getSellPrice();
        if(typeof body!="string" || body.len()==0 || body.len()>256 || (typeof price!="integer" && typeof price!="float") || !(price>=1 && price<=1000000) || price!=price.tointeger()) return null;
        return {Pin=pin,Original=original,Body=body,Before=_gold(),Price=price};
    },
    function invoke(_args,_player,_gold,_stockCall)
    {
        if(this.m.Screen==null || this.m.Busy) return _stockCall(_args);
        local pending=null;
        try {pending=this.capture(_args,_player,_gold);} catch(err) {pending=null;}
        this.m.Busy=true;
        local result=null;
        try {result=_stockCall(_args);} catch(err) {this.m.Busy=false; throw err;}
        if(pending!=null)
        {
            try
            {
                local now=this.m.Scope(this.m.Screen);
                if(result!=null && "Result" in result && result.Result==0 &&
                    typeof now=="table" && "Town" in now && "Stock" in now &&
                    now.Town==pending.Pin.Town && now.Stock==pending.Pin.Stock &&
                    _gold()==pending.Before+pending.Price &&
                    this.count(_player,pending.Original)==0 && this.count(now.Stock,pending.Original)==1 &&
                    this.m.Fingerprint(pending.Original)==pending.Body)
                    this.m.Emit(now.Town,now.Stock,pending.Original,pending.Body);
            }
            catch(err) {} // Never re-run or overwrite the original vanilla transaction.
        }
        this.m.Busy=false;
        return result;
    }
};
