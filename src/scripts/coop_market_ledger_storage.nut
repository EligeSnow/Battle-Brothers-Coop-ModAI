// Canonical snapshot for a verified native save candidate. It contains only
// the market authority's item descriptors and IDs, never a peer save, wallet,
// native item pointer or authorization to repeat a purchase.
this.coop_market_ledger_storage <- {
    Limit=60000,
    Codes={LISTED="L",SOLD="S",RESERVED="R",HELD="H"},
    function encode(_input,_wire,_ledger)
    {
        if(typeof _input!="table" || _wire==null || _ledger==null ||
            !_wire.exact(_input,["Version","Session","Revision","A","B","Rows"]) ||
            _input.Version!=1 || !_wire.bounded(_input.Session,"18446744073709551615") ||
            typeof _input.Revision!="integer" || _input.Revision<0 || _input.Revision>10000000 ||
            typeof _input.A!="integer" || _input.A<0 || _input.A>2147483647 ||
            typeof _input.B!="integer" || _input.B<0 || _input.B>2147483647 ||
            typeof _input.Rows!="array" || _input.Rows.len()>1024) return null;
        local rows=_input.Rows,out="MLC1;"+_input.Session+";"+_input.Revision+";"+_input.A+";"+_input.B+";"+rows.len(),
            prev=null;
        foreach(r in rows)
        {
            if(!_wire.exact(r,["ID","Town","Body","Status","Buyer","Nonce"]) ||
                typeof r.ID!="string" || r.ID.len()<9 || r.ID[7]!=58 ||
                !_wire.role(r.ID.slice(0,7)) || !_wire.bounded(r.ID.slice(8),"2147483647") ||
                !_ledger.stableTown(r.Town) || _wire.item(r.Body)==null ||
                !(r.Status in this.Codes) || prev!=null && r.ID<=prev) return null;
            local held=r.Status=="RESERVED" || r.Status=="HELD";
            if(held ? !_wire.role(r.Buyer) || !_wire.serial(r.Nonce) : r.Buyer!=null || r.Nonce!=null) return null;
            out+=";"+r.ID+"|"+r.Town+"|"+r.Body+"|"+this.Codes[r.Status]+"|"+(held ? r.Buyer+"|"+r.Nonce:"-|0");
            if(out.len()>this.Limit) return null;
            prev=r.ID;
        }
        return out;
    },
    function parse(_seed,_text,_wire,_ledger)
    {
        if(typeof _text!="string" || _wire==null || _ledger==null || _text.len()>this.Limit) return null;
        local f=_wire.split(_text,59);
        if(f.len()<6 || f[0]!="MLC1" || f[1]!=_seed) return null;
        local v={Version=1,Session=_seed,Revision=_wire.number(f[2],"10000000",true),
            A=_wire.number(f[3],"2147483647",true),B=_wire.number(f[4],"2147483647",true),Rows=[]},
            count=_wire.number(f[5],"1024",true);
        if(count==null || f.len()!=count+6) return null;
        local status={L="LISTED",S="SOLD",R="RESERVED",H="HELD"};
        for(local i=6;i<f.len();++i)
        {
            local r=_wire.split(f[i],124);
            if(r.len()!=6 || !(r[3] in status)) return null;
            v.Rows.push({ID=r[0],Town=r[1],Body=r[2],Status=status[r[3]],
                Buyer=r[4]=="-" ? null:r[4],Nonce=r[5]=="0" ? null:_wire.number(r[5],"2147483647")});
        }
        return this.encode(v,_wire,_ledger)==_text ? v:null;
    }
};
