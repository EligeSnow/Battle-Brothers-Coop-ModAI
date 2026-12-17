// Isolated save/load observer. An audit row is not a network receipt or
// permission to apply a transaction. This helper never mutates a save or stash.
this.coop_market_checkpoint_receipt <- {
    function decimal(_v,_max)
    {
        if(typeof _v!="string" || _v.len()==0 || _v.len()>_max.len() ||
            (_v.len()>1 && _v[0]==48)) return false;
        foreach(c in _v) if(c<48 || c>57) return false;
        return _v.len()<_max.len() || _v<=_max;
    },
    function coord(_v)
    {
        return typeof _v=="integer" && _v>=-99999 && _v<=99999;
    },
    function side(_s) {return _s=="party_A" || _s=="party_B";},
    function text(_v,_codec)
    {
        if(typeof _v!="table" || _codec==null) return null;
        foreach(k in ["Seed","Trade","X","Y","Role","Buyer","Item","Gold"])
            if(!(k in _v)) return null;
        if(!this.decimal(_v.Seed,"18446744073709551615") || _v.Seed=="0" ||
            !this.decimal(_v.Trade,"18446744073709551615") || _v.Trade=="0" ||
            !this.coord(_v.X) || !this.coord(_v.Y) || !this.side(_v.Role) || !this.side(_v.Buyer) ||
            typeof _v.Item!="string" || _v.Item.len()>30 || _v.Item.find(";")!=null ||
            typeof _v.Gold!="integer" || _v.Gold<0 || _v.Gold>2147483647) return null;
        local item=_codec.build(_v.Item);
        if(item==null || _codec.encode(item)!=_v.Item) return null;
        return "MCS1;seed="+_v.Seed+";trade="+_v.Trade+";town="+_v.X+","+_v.Y+";role="+_v.Role+
            ";buyer="+_v.Buyer+";item="+_v.Item+";gold="+_v.Gold;
    },
    function part(_v,_ch)
    {
        local a=[],i=0,n=null;
        while((n=_v.find(_ch,i))!=null)
        {
            a.push(_v.slice(i,n));
            i=n+_ch.len();
        }
        a.push(_v.slice(i));
        return a;
    },
    function parse(_row,_codec)
    {
        if(typeof _row!="string" || _row.len()>220) return null;
        local f=this.part(_row,";");
        if(f.len()!=8 || f[0]!="MCS1") return null;
        local k=["seed=","trade=","town=","role=","buyer=","item=","gold="];
        for(local i=0;i<k.len();++i) if(f[i+1].find(k[i])!=0) return null;
        local c=this.part(f[3].slice(5),","),g=f[7].slice(5);
        if(c.len()!=2 || !this.decimal(g,"2147483647")) return null;
        local xy=[];
        foreach(s in c)
        {
            local neg=s.find("-")==0,num=neg ? s.slice(1) : s;
            if(!this.decimal(num,"99999") || neg && num=="0") return null;
            xy.push(s.tointeger());
        }
        local v={Seed=f[1].slice(5),Trade=f[2].slice(6),X=xy[0],Y=xy[1],
            Role=f[4].slice(5),Buyer=f[5].slice(6),Item=f[6].slice(5),Gold=g.tointeger()};
        return this.text(v,_codec)==_row ? v : null;
    },
    function count(_stash,_body,_codec)
    {
        local n=0;
        foreach(i in _stash.getItems()) if(i!=null && _codec.encode(i)==_body) ++n;
        return n;
    },
    function verify(_row,_identity,_stock,_player,_gold,_codec)
    {
        if(_stock==null || _player==null || _stock==_player || typeof _identity!="table") return false;
        try
        {
            local v=this.parse(_row,_codec);
            return v!=null && v.Seed==_identity.Seed && v.Trade==_identity.Trade &&
                v.X==_identity.X && v.Y==_identity.Y && v.Role==_identity.Role && v.Buyer==_identity.Buyer &&
                v.Item==_identity.Item && v.Gold==_gold && this.count(_stock,v.Item,_codec)==0 &&
                this.count(_player,v.Item,_codec)==(v.Role==v.Buyer ? 1 : 0);
        }
        catch(_){return false;}
    }
};
