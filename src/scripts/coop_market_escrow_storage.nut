// Canonical seller-side file state for a validated market checkpoint.
this.coop_market_escrow_storage <- {
    Limit=60000,
    Codes={LISTED="L",SOLD="S",RETURNED="R",UNCERTAIN="U"},
    function encode(_seed,_role,_rows,_wire,_ledger)
    {
        if(_wire==null || _ledger==null || !_wire.bounded(_seed,"18446744073709551615") ||
            !_wire.role(_role) || typeof _rows!="array" || _rows.len()>1024) return null;
        local out="MSE1;"+_seed+";"+_role+";"+_rows.len(),last=0;
        foreach(r in _rows)
        {
            if(!_wire.exact(r,["Sale","Town","Item","Status","LastHostRequest"]) ||
                !_wire.serial(r.Sale) || r.Sale<=last || !_ledger.stableTown(r.Town) ||
                _wire.item(r.Item)==null || !(r.Status in this.Codes) ||
                typeof r.LastHostRequest!="integer" || r.LastHostRequest<0 || r.LastHostRequest>2147483647)
                return null;
            out+=";"+r.Sale+"|"+r.Town+"|"+r.Item+"|"+this.Codes[r.Status]+"|"+r.LastHostRequest;
            if(out.len()>this.Limit) return null;
            last=r.Sale;
        }
        return out;
    },
    function parse(_seed,_role,_text,_wire,_ledger)
    {
        if(typeof _text!="string" || _text.len()>this.Limit || _wire==null || _ledger==null) return null;
        local f=_wire.split(_text,59);
        if(f.len()<4 || f[0]!="MSE1" || f[1]!=_seed || f[2]!=_role) return null;
        local n=_wire.number(f[3],"1024",true), rows=[],
            statuses={L="LISTED",S="SOLD",R="RETURNED",U="UNCERTAIN"};
        if(n==null || f.len()!=n+4) return null;
        for(local i=4;i<f.len();++i)
        {
            local r=_wire.split(f[i],124);
            if(r.len()!=5 || !(r[3] in statuses)) return null;
            rows.push({Sale=_wire.number(r[0],"2147483647"),Town=r[1],Item=r[2],
                Status=statuses[r[3]],LastHostRequest=_wire.number(r[4],"2147483647",true)});
        }
        return this.encode(_seed,_role,rows,_wire,_ledger)==_text ? rows:null;
    }
};
