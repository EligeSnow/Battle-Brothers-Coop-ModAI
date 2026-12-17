// Canonical wire form of the host's trophy-board publication.
// Call decode only for a separately role-authenticated ordered message.
this.coop_item_claim_projection_wire <- {
    m={CommandWire=null},
    States=[
        {Status="AVAILABLE",Owner=null},
        {Status="RESERVED",Owner="party_A"},
        {Status="RESERVED",Owner="party_B"},
        {Status="TAKEN",Owner="party_A"},
        {Status="TAKEN",Owner="party_B"}
    ],
    Answers={G="GRANTED",C="COMMITTED",N="VERIFIED_NO_WRITE",F="FULL",U="UNAVAILABLE"},
    function configure(_commandWire)
    {
        if(this.m.CommandWire!=null || _commandWire==null) return false;
        this.m.CommandWire=_commandWire;
        return true;
    },
    function key(_seed,_battle,_site)
    {
        return this.m.CommandWire!=null && this.m.CommandWire.key(_seed,_battle,_site);
    },
    function number(_s,_cap)
    {
        if(_s=="0") return 0;
        return this.m.CommandWire.decimal(_s,_cap) ? _s.tointeger() : null;
    },
    function split(_s,_ch)
    {
        local a=[], start=0;
        for(local i=0;i<_s.len();++i)
            if(_s[i]==_ch) {a.push(_s.slice(start,i));start=i+1;}
        a.push(_s.slice(start)); return a;
    },
    function encode(_seed,_battle,_site,_packet)
    {
        if(!this.key(_seed,_battle,_site) || typeof _packet!="table") return null;
        foreach(k in ["View","Grant","Final","Both"]) if(!(k in _packet)) return null;
        local view=_packet.View, board=_seed+":"+_battle+":"+_site;
        if(typeof view!="table" || typeof _packet.Both!="bool" ||
            (_packet.Grant!=null && (_packet.Final!=null || _packet.Both))) return null;
        foreach(k in ["Board","Revision","Slots"]) if(!(k in view)) return null;
        if(view.Board!=board || typeof view.Revision!="integer" || view.Revision<0 ||
            view.Revision>2147483647 || typeof view.Slots!="array" || view.Slots.len()>32) return null;
        local rows="";
        foreach(i,s in view.Slots)
        {
            if(typeof s!="table" || !("Serial" in s) || s.Serial!=i+1 ||
                !("Status" in s) || !("Owner" in s)) return null;
            local index=null;
            foreach(j,x in this.States) if(s.Status==x.Status && s.Owner==x.Owner) index=j;
            if(index==null || (_packet.Both && (index==1 || index==2))) return null;
            rows+=index;
        }
        local a=_packet.Grant!=null ? _packet.Grant : _packet.Final, answer="-";
        if(a!=null)
        {
            if(typeof a!="table") return null;
            foreach(k in ["Board","Role","Serial","Nonce","Revision","Code","Token"])
                if(!(k in a)) return null;
            if(a.Board!=board || a.Role!="party_B" || a.Revision!=view.Revision ||
                typeof a.Serial!="integer" || a.Serial<1 || a.Serial>rows.len() ||
                typeof a.Nonce!="integer" || a.Nonce<1 || a.Nonce>2147483647) return null;
            local code=null;
            foreach(k,v in this.Answers) if(a.Code==v) code=k;
            if(code==null || (code=="G")!=(_packet.Grant!=null)) return null;
            local expected=code=="F" || code=="U" ? null : board+":party_B:"+a.Serial+":"+a.Nonce;
            if(a.Token!=expected || (code=="G" && rows[a.Serial-1]!=50) ||
                (code=="C" && rows[a.Serial-1]!=52) || (code=="N" && rows[a.Serial-1]!=48)) return null;
            answer=code+","+a.Serial+","+a.Nonce;
        }
        return "ITP1;seed="+_seed+";battle="+_battle+";site="+_site+";rev="+view.Revision+
            ";both="+(_packet.Both ? "1" : "0")+";slots="+(rows=="" ? "-" : rows)+";answer="+answer;
    },
    function decode(_doc,_seed,_battle,_site,_authenticatedRole)
    {
        if(_authenticatedRole!="party_A" || !this.key(_seed,_battle,_site) ||
            typeof _doc!="string" || _doc.len()>200 || _doc.find("ITP1;")!=0) return null;
        local a=this.split(_doc,59), board=_seed+":"+_battle+":"+_site;
        if(a.len()!=8 || a[1]!="seed="+_seed || a[2]!="battle="+_battle || a[3]!="site="+_site ||
            a[4].find("rev=")!=0 || (a[5]!="both=0" && a[5]!="both=1") ||
            a[6].find("slots=")!=0 || a[7].find("answer=")!=0) return null;
        local rev=this.number(a[4].slice(4),"2147483647"), rows=a[6].slice(6), slots=[];
        if(rev==null || rows.len()==0 || rows.len()>32) return null;
        if(rows!="-")
        {
            foreach(c in rows)
            {
                if(c<48 || c>52) return null;
                local e=this.States[c-48];
                slots.push({Serial=slots.len()+1,Status=e.Status,Owner=e.Owner});
            }
        }
        local out={View={Board=board,Revision=rev,Slots=slots},Grant=null,Final=null,Both=a[5]=="both=1"};
        local raw=a[7].slice(7);
        if(raw!="-")
        {
            local f=this.split(raw,44);
            if(f.len()!=3 || !(f[0] in this.Answers)) return null;
            local i=this.number(f[1],"32"), n=this.number(f[2],"2147483647");
            if(i==null || i==0 || n==null || n==0) return null;
            local answer={Board=board,Role="party_B",Code=this.Answers[f[0]],Serial=i,Nonce=n,Revision=rev,
                Token=f[0]=="F" || f[0]=="U" ? null : board+":party_B:"+i+":"+n};
            if(f[0]=="G") out.Grant=answer;
            else out.Final=answer;
        }
        return this.encode(_seed,_battle,_site,out)==_doc ? out : null;
    }
};
