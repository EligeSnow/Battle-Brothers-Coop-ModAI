// Strict command records for shared trophies; the socket layer supplies sender identity.
// The transport must already have authenticated the session and direction.
this.coop_item_claim_wire <- {
    Fields=["seed","battle","site","role","no","item","action"],
    function decimal(_s,_cap)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>_cap.len() || (_s.len()>1 && _s[0]==48)) return false;
        local lower=_s.len()<_cap.len();
        for(local i=0;i<_s.len();++i)
        {
            if(_s[i]<48 || _s[i]>57) return false;
            if(!lower && _s[i]>_cap[i]) return false;
            if(!lower && _s[i]<_cap[i]) lower=true;
        }
        return _s!="0";
    },
    function key(_seed,_battle,_site)
    {
        return this.decimal(_seed,"18446744073709551615") &&
            this.decimal(_battle,"18446744073709551615") && this.decimal(_site,"2147483647");
    },
    function encode(_seed,_battle,_site,_role,_nonce,_serial,_event)
    {
        if(!this.key(_seed,_battle,_site) || (_role!="party_A" && _role!="party_B") ||
            typeof _nonce!="integer" || _nonce<=0 || _nonce>2147483647 || typeof _serial!="integer" ||
            (_event=="leave" ? _serial!=0 : _serial<1 || _serial>32) ||
            (_event!="pick" && _event!="committed" && _event!="no_write" && _event!="leave")) return null;
        return "ITC1;seed="+_seed+";battle="+_battle+";site="+_site+";role="+_role+
            ";no="+_nonce+";item="+_serial+";action="+_event;
    },
    function decode(_doc,_seed,_battle,_site,_authenticatedRole)
    {
        if(typeof _doc!="string" || _doc.len()<48 || _doc.len()>160 || _doc.find("ITC1;")!=0 ||
            !this.key(_seed,_battle,_site)) return null;
        local v=[], start=5;
        foreach(k in this.Fields)
        {
            local stop=_doc.find(";",start);
            if(stop==null) stop=_doc.len();
            local p=k+"=";
            if(stop<=start+p.len() || _doc.slice(start,start+p.len())!=p) return null;
            v.push(_doc.slice(start+p.len(),stop));
            start=stop+1;
        }
        if(start!=_doc.len()+1 || v[0]!=_seed || v[1]!=_battle || v[2]!=_site || v[3]!=_authenticatedRole ||
            !this.decimal(v[4],"2147483647") || (v[5]!="0" && !this.decimal(v[5],"32"))) return null;
        local n=v[4].tointeger(), item=v[5].tointeger();
        if(this.encode(_seed,_battle,_site,_authenticatedRole,n,item,v[6])!=_doc) return null;
        return {Board=_seed+":"+_battle+":"+_site, Role=_authenticatedRole, Nonce=n, Serial=item, Action=v[6]};
    }
};
