// Standard-arena consent only. No encounter assignment, native battle,
// contract state, payment, stock assets, or auto-accept lives here.
this.coop_arena_admission_gate <- {
    m={ C=null, Status="OFF", Offer=null, Decision=null, Since=null, Used=false },

    function uint(_s,_cap)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>_cap.len() || _s[0]==48) return false;
        local lower=_s.len()<_cap.len();
        for(local i=0;i<_s.len();++i)
        {
            if(_s[i]<48 || _s[i]>57 || (!lower && _s[i]>_cap[i])) return false;
            if(!lower && _s[i]<_cap[i]) lower=true;
        }
        return true;
    },

    function configure(_c)
    {
        if(this.m.Status!="OFF" || typeof _c!="table") return false;
        foreach(k in ["Role","Seed","Town","Contract","Now","Live","Owner","LocalSlots","GuestProof"])
            if(!(k in _c)) return false;
        if((_c.Role!="party_A" && _c.Role!="party_B") || !this.uint(_c.Seed,"18446744073709551615") ||
            !this.uint(_c.Town,"2147483647") || !this.uint(_c.Contract,"2147483647")) return false;
        foreach(k in ["Now","Live","Owner","LocalSlots","GuestProof"])
            if(typeof _c[k]!="function") return false;
        this.m.C=clone _c;this.m.Status="IDLE";
        return true;
    },

    function split(_s,_sep)
    {
        local a=[], start=0;
        for(local i=0;i<_s.len();++i)
            if(_s[i]==_sep) {a.push(_s.slice(start,i));start=i+1;}
        a.push(_s.slice(start));return a;
    },

    function slots(_list,_max)
    {
        if(typeof _list!="array" || _list.len()<1 || _list.len()>_max) return null;
        local prev=0,out="";
        foreach(x in _list)
        {
            if(typeof x!="integer" || x<=prev || x>64) return null;
            out+=(out=="" ? "" : ",")+x;prev=x;
        }
        return out;
    },

    function decodeSlots(_text,_max)
    {
        local rows=this.split(_text,44), out=[];
        if(rows.len()>_max) return null;
        foreach(s in rows) {if(!this.uint(s,"64"))return null;out.push(s.tointeger());}
        return this.slots(out,_max)==_text ? out : null;
    },

    function prefix(_kind,_nonce)
    {
        local c=this.m.C;
        return _kind+";seed="+c.Seed+";town="+c.Town+";contract="+c.Contract+";offer="+_nonce;
    },

    function stageOK()
    {
        local c=this.m.C;
        if(c==null || this.m.Status=="BLOCKED" || this.m.Status=="DECLINED" || this.m.Status=="USED")
            return false;
        try
        {
            local now=c.Now();
            if(c.Live()!=true || (typeof now!="integer" && typeof now!="float") || !(now>=0) ||
               (this.m.Since!=null && (now<this.m.Since || now-this.m.Since>30.0)))
            {this.m.Status="BLOCKED";return false;}
            return true;
        }
        catch(_) {this.m.Status="BLOCKED";return false;}
    },

    // Caller uses only the actual host's native Standard Arena Start intent.
    function invite(_nonce,_hostSlots)
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_A" || this.m.Status!="IDLE" || !this.stageOK() ||
           !this.uint(_nonce,"2147483647")) return null;
        local host=this.slots(_hostSlots,2);
        if(host==null) return null;
        try
        {
            if(c.Owner(c.Town,c.Contract)!=true || c.LocalSlots(clone _hostSlots)!=true) return null;
            this.m.Since=c.Now();
            local body=this.prefix("ARO1",_nonce)+";host="+host;
            this.m.Offer={Nonce=_nonce,Host=clone _hostSlots,HostText=host,Body=body};
            this.m.Status="INVITED";
            return body;
        }
        catch(_) {this.m.Status="BLOCKED";return null;}
    },

    // _authenticatedRole must come from the already authenticated peer lane.
    function seeInvite(_authenticatedRole,_body)
    {
        local c=this.m.C;
        if(c==null || c.Role!="party_B" || _authenticatedRole!="party_A" ||
            this.m.Status!="IDLE" || !this.stageOK() ||
            typeof _body!="string" || _body.len()>125) return false;
        local a=this.split(_body,59);
        if(a.len()!=6 || a[4].find("offer=")!=0 || a[5].find("host=")!=0) return false;
        local nonce=a[4].slice(6), host=a[5].slice(5);
        if(!this.uint(nonce,"2147483647") || _body!=this.prefix("ARO1",nonce)+";host="+host)
            return false;
        local rows=this.decodeSlots(host,2);
        if(rows==null) return false;
        this.m.Since=c.Now();
        this.m.Offer={Nonce=nonce,Host=rows,HostText=host,Body=_body};
        this.m.Status="INVITED";
        return true;
    },

    // Caller obtains this vote only from an explicit local guest control.
    // Previewing the invitation never enters this function on its own.
    function vote(_accept,_guestSlots)
    {
        local c=this.m.C,o=this.m.Offer;
        if(c==null || c.Role!="party_B" || this.m.Status!="INVITED" ||
           typeof _accept!="bool" || !this.stageOK()) return null;
        local guest="-";
        if(_accept)
        {
            guest=this.slots(_guestSlots,3-o.Host.len());
            if(guest==null) return null;
            try {if(c.LocalSlots(clone _guestSlots)!=true) return null;}
            catch(_) {this.m.Status="BLOCKED";return null;}
        }
        else if(typeof _guestSlots!="array" || _guestSlots.len()!=0) return null;
        local text=this.prefix("ARA1",o.Nonce)+";host="+o.HostText+
            ";vote="+(_accept ? "accept" : "decline")+";guest="+guest;
        this.m.Decision=text;this.m.Status=_accept ? "VOTED" : "DECLINED";
        return text;
    },

    function seeVote(_authenticatedRole,_body)
    {
        local c=this.m.C,o=this.m.Offer;
        if(c==null || c.Role!="party_A" || _authenticatedRole!="party_B" ||
           this.m.Status!="INVITED" || !this.stageOK() || typeof _body!="string" || _body.len()>150)
            return false;
        local prefix=this.prefix("ARA1",o.Nonce)+";host="+o.HostText+";vote=";
        if(_body==prefix+"decline;guest=-")
        {
            this.m.Decision=_body;this.m.Status="DECLINED";
            return true;
        }
        local accept=prefix+"accept;guest=";
        if(_body.find(accept)!=0) return false;
        local rows=this.decodeSlots(_body.slice(accept.len()),3-o.Host.len());
        if(rows==null) return false;
        try
        {
            if(c.Owner(c.Town,c.Contract)!=true || c.LocalSlots(clone o.Host)!=true ||
                c.GuestProof(clone rows)!=true) {this.m.Status="BLOCKED";return false;}
        }
        catch(_) {this.m.Status="BLOCKED";return false;}
        this.m.Decision={Body=_body,Guest=rows};
        this.m.Status="AGREED";
        return true;
    },

    // Only host can obtain this one-shot evidence. A caller must still check
    // real arena assignment/launch and bind both role rosters to it. This
    // module never calls native stock startScriptedCombat.
    function takeHostConsent()
    {
        local c=this.m.C,o=this.m.Offer;
        if(c==null || c.Role!="party_A" || this.m.Status!="AGREED" || this.m.Used ||
           !this.stageOK()) return null;
        try
        {
            if(c.Owner(c.Town,c.Contract)!=true || c.LocalSlots(clone o.Host)!=true ||
               c.GuestProof(clone this.m.Decision.Guest)!=true)
            {this.m.Status="BLOCKED";return null;}
        }
        catch(_) {this.m.Status="BLOCKED";return null;}
        this.m.Used=true;this.m.Status="USED";
        return {Seed=c.Seed,Town=c.Town,Contract=c.Contract,Nonce=o.Nonce,
                Host=clone o.Host,Guest=clone this.m.Decision.Guest,
                Offer=o.Body,Approval=this.m.Decision.Body};
    }
};
