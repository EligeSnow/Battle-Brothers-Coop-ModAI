// Pure m-lane messages. No player, shop, ledger, item construction or IO.
this.coop_market_live_wire <- {
    MaxText=900, MaxRows=12,
    function role(r){return r=="party_A" || r=="party_B";},
    function serial(n){return typeof n=="integer" && n>0 && n<=2147483647;},
    function coord(n){return typeof n=="integer" && n>=-999999 && n<=999999;},
    function bounded(s,max,allowZero=false)
    {
        if(typeof s!="string" || s.len()==0 || s.len()>max.len() ||
           (s.len()>1 && s[0]==48) || (!allowZero && s=="0")) return false;
        foreach(c in s) if(c<48 || c>57) return false;
        return s.len()<max.len() || s<=max;
    },
    function number(s,max,allowZero=false)
    {
        return this.bounded(s,max,allowZero) ? s.tointeger() : null;
    },
    function signed(s)
    {
        if(typeof s!="string" || s.len()==0) return null;
        if(s[0]!=45) return this.number(s,"999999",true);
        local n=this.number(s.slice(1),"999999");
        return n==null ? null : -n;
    },
    function split(s,b)
    {
        local a=[], start=0;
        for(local i=0;i<s.len();++i) if(s[i]==b) {a.push(s.slice(start,i));start=i+1;}
        a.push(s.slice(start)); return a;
    },
    function exact(t,ks)
    {
        if(typeof t!="table" || t.len()!=ks.len()) return false;
        foreach(k in ks) if(!(k in t)) return false;
        return true;
    },
    function item(body)
    {
        if(typeof body!="string" || body.len()>25) return null;
        local x=this.split(body,44);
        if(x.len()!=4 || x[0]!="MR1") return null;
        local type=this.number(x[1],"6"), hp=this.number(x[2],"300000",true);
        if(type==null || hp==null) return null;
        local ammo=type==4 ? this.number(x[3],"10",true) : x[3]=="-1" ? -1 : null;
        return ammo==null ? null : {Type=type,ConditionMilli=hp,Ammo=ammo};
    },
    function direction(op,from,to)
    {
        if(op=="SALE" || op=="BUY" || op=="RESULT" || op=="QUERY") return from=="party_B" && to=="party_A";
        if(op=="VIEW" || op=="GRANT" || op=="DISPOSITION") return from=="party_A" && to=="party_B";
        return false;
    },
    function row(q)
    {
        if(!this.exact(q,["Seller","Sale","Count","Item"]) || !this.role(q.Seller) ||
           !this.serial(q.Sale) || typeof q.Count!="integer" || q.Count!=1 || this.item(q.Item)==null) return null;
        return q.Seller+":"+q.Sale+":"+q.Count+":"+q.Item;
    },
    function transfer(v,_seller)
    {
        if(!this.serial(v.Request) || !this.role(v.Seller) || v.Seller!=_seller ||
           !this.serial(v.Sale) || typeof v.Count!="integer" || v.Count!=1 || this.item(v.Item)==null) return null;
        return v.Request+";"+v.Seller+";"+v.Sale+";"+v.Count+";"+v.Item;
    },
    // Seed and direction are explicit external inputs from the trusted
    // session; callers must never obtain origin from the untrusted envelope.
    function encode(op,seed,from,to,v)
    {
        if(!this.direction(op,from,to) || !this.bounded(seed,"18446744073709551615") ||
           typeof v!="table" || !("X" in v) || !("Y" in v) || !this.coord(v.X) || !this.coord(v.Y)) return null;
        local header="ML1;"+op+";"+seed+";"+v.X+";"+v.Y+";", tail=null;
        if(op=="QUERY")
        {
            if(!this.exact(v,["X","Y","Request","Revision"]) || !this.serial(v.Request) ||
               typeof v.Revision!="integer" || v.Revision<0 || v.Revision>2147483647) return null;
            tail=v.Request+";"+v.Revision;
        }
        else if(op=="SALE")
        {
            if(!this.exact(v,["X","Y","Sale","Count","Item"]) || !this.serial(v.Sale) ||
               typeof v.Count!="integer" || v.Count!=1 || this.item(v.Item)==null) return null;
            tail=v.Sale+";"+v.Count+";"+v.Item;
        }
        else if(op=="VIEW")
        {
            if(!this.exact(v,["X","Y","Revision","Rows"]) || typeof v.Revision!="integer" ||
               v.Revision<0 || v.Revision>2147483647 || typeof v.Rows!="array" ||
               v.Rows.len()>this.MaxRows) return null;
            tail=v.Revision+";"+v.Rows.len();
            local last=null;
            foreach(r in v.Rows)
            {
                local line=this.row(r);
                if(line==null || (last!=null && (r.Seller<last.Seller ||
                   (r.Seller==last.Seller && r.Sale<=last.Sale)))) return null;
                last=r;
                tail+=";"+line;
            }
        }
        else
        {
            local ks=["X","Y","Request","Seller","Sale","Count","Item"];
            if(op!="BUY") ks.push("Code");
            if(!this.exact(v,ks)) return null;
            tail=this.transfer(v,op=="DISPOSITION" ? "party_B":"party_A");
            if(tail==null) return null;
            if(op=="GRANT")
            {
                if(v.Code!="GRANTED" && v.Code!="UNAVAILABLE") return null;
                tail+=";"+v.Code;
            }
            if(op=="RESULT" || op=="DISPOSITION")
            {
                if(v.Code!="COMMITTED" && v.Code!="VERIFIED_NO_WRITE" && v.Code!="UNCERTAIN") return null;
                tail+=";"+v.Code;
            }
        }
        local text=header+tail;
        return text.len()<=this.MaxText ? text : null;
    },
    function read(text,seed,from,to)
    {
        if(typeof text!="string" || text.len()>this.MaxText || text.len()<13) return null;
        foreach(c in text) if(c<33 || c>126) return null;
        local f=this.split(text,59);
        if(f.len()<7 || f[0]!="ML1" || f[2]!=seed || !this.direction(f[1],from,to)) return null;
        local op=f[1], v={X=this.signed(f[3]),Y=this.signed(f[4])};
        if(op=="QUERY")
        {
            if(f.len()!=7) return null;
            v.Request <- this.number(f[5],"2147483647");
            v.Revision <- this.number(f[6],"2147483647",true);
        }
        else if(op=="SALE")
        {
            if(f.len()!=8) return null;
            v.Sale <- this.number(f[5],"2147483647");
            v.Count <- this.number(f[6],"1");
            v.Item <- f[7];
        }
        else if(op=="VIEW")
        {
            local count=this.number(f[6],this.MaxRows.tostring(),true);
            if(count==null || f.len()!=7+count) return null;
            v.Revision <- this.number(f[5],"2147483647",true);
            v.Rows <- [];
            for(local i=7;i<f.len();++i)
            {
                local r=this.split(f[i],58);
                if(r.len()!=4) return null;
                v.Rows.push({Seller=r[0],Sale=this.number(r[1],"2147483647"),
                    Count=this.number(r[2],"1"),Item=r[3]});
            }
        }
        else
        {
            if(f.len()!=(op=="BUY"?10:11)) return null;
            v.Request <- this.number(f[5],"2147483647");
            v.Seller <- f[6];
            v.Sale <- this.number(f[7],"2147483647");
            v.Count <- this.number(f[8],"1");
            v.Item <- f[9];
            if(op!="BUY") v.Code <- f[10];
        }
        return this.encode(op,seed,from,to,v)==text ? {Op=op,Seed=seed,From=from,To=to,Value=v} : null;
    }
};


