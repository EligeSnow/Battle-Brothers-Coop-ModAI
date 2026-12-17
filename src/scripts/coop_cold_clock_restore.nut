// Post-Preview: restore the verified logical clock without advancing the
// engine's already-loaded campaign. Only the host may emit bounded advances.
this.coop_cold_clock_restore <- {
    m={Root=null,Role=null,Seed=null,Target=null,Pending=null,Last=null,Final=null},
    function digits(_s,_cap)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>_cap.len() ||
           (_s.len()>1 && _s[0]==48) || _s.len()==_cap.len() && _s>_cap) return false;
        foreach(c in _s) if(c<48 || c>57) return false;
        return true;
    },
    function number(_s)
    {
        return this.digits(_s,"87840") ? _s.tointeger():null;
    },
    function parts(_s)
    {
        local a=[],p=0;
        for(local i=0;i<_s.len();++i) if(_s[i]==59){a.push(_s.slice(p,i));p=i+1;}
        a.push(_s.slice(p));return a;
    },
    function start(_root,_frontier)
    {
        local m=this.m;
        if(m.Root!=null || _root==null || typeof _frontier!="string" || _frontier.len()>160) return false;
        local p=this.parts(_frontier), role=_root.coopNativeLocalPartyId(), seed=_root.coopNativeSessionSeed();
        if((role!="party_A" && role!="party_B") || !this.digits(seed,"18446744073709551615") || seed=="0" ||
           p.len()!=7 || p[0]!="F1" || p[1]!="seed="+seed || p[2].find("seq=")!=0 ||
           p[3].find("tick=")!=0 || p[4].find("roster=")!=0 || p[5].find("command=")!=0 ||
           p[6].find("host=")!=0) return false;
        local target=this.number(p[3].slice(5)), s=p[2].slice(4);
        if(target==null || !this.digits(s,"18446744073709551615") || s=="0") return false;
        m.Root=_root;m.Role=role;m.Seed=seed;m.Target=target;
        return true;
    },
    function observed()
    {
        local m=this.m, doc=m.Root.coopNativeWorldSnapshot();
        if(typeof doc!="string" || doc.len()>125) return null;
        local p=this.parts(doc);
        if(p.len()!=6 || p[0]!="W1" || p[1].find("seq=")!=0 || p[2]!="seed="+m.Seed ||
            p[3].find("A=")!=0 || p[4].find("B=")!=0 || p[5].find("tick=")!=0) return null;
        return this.number(p[5].slice(5));
    },
    function final(_result){this.m.Final=_result;return _result;},
    function pump()
    {
        local m=this.m,r=m.Root;
        if(m.Final!=null) return m.Final;
        if(r==null || r.coopNativeLocalPartyId()!=m.Role || r.coopNativeSessionSeed()!=m.Seed)
            return this.final("REFUSED");
        if(r.coopNativePeerLink()!="LIVE" || r.coopNativeWorldPhase()!="WORLD") return "WAIT";
        local seen=this.observed();
        if(seen==null) return "WAIT";
        if(seen>m.Target || m.Last!=null && seen<m.Last) return this.final("REFUSED");
        if(m.Pending!=null)
        {
            if(seen==m.Last) return "WAIT";
            if(seen!=m.Pending) return this.final("REFUSED");
            m.Pending=null;
        }
        m.Last=seen;
        if(seen==m.Target) return this.final("READY");
        if(m.Role=="party_B") return "WAIT";
        if(r.coopNativeWorldPauseState()!="RUNNING") return "WAIT";
        local left=m.Target-seen, step=left<24 ? left:24;
        if(r.coopNativeWorldController("advance:"+step)!="ACK") return this.final("REFUSED");
        m.Pending=seen+step;
        return "WAIT";
    }
};