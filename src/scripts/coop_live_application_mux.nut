// Production application-lane ownership. Each controller receives only its
// registered logical inbox; no test marker, script path or stock write here.
this.coop_live_application_mux <- {
    m={Root=null,Role=null,Seed=null,Armed=false,Frozen=false,Inbox=null},
    function route(_v)
    {
        if(_v=="t" || _v=="m" || _v=="o" || _v=="w") return _v;
        return _v=="invitation" || _v=="activation" ? "c":null;
    },
    function configure(_root)
    {
        if(this.m.Root!=null || _root==null) return false;
        foreach(k in ["coopNativeArmApplicationLane","coopNativePublishApplication",
            "coopNativeTakeApplication","coopNativeApplicationAcked","coopNativeSessionSeed",
            "coopNativeLocalPartyId","coopNativePeerLink"])
            if(!(k in _root) || typeof _root[k]!="function") return false;
        local role=_root.coopNativeLocalPartyId(), seed=_root.coopNativeSessionSeed();
        if((role!="party_A" && role!="party_B") || !this.decimal(seed,false)) return false;
        this.m.Root=_root;
        this.m.Role=role;
        this.m.Seed=seed;
        this.m.Inbox={invitation=null,activation=null};
        return true;
    },
    function decimal(_s,_zero)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>20 || (!_zero && _s=="0") ||
            (_s.len()>1 && _s[0]==48) || _s.len()==20 && _s>"18446744073709551615") return false;
        foreach(c in _s) if(c<48 || c>57) return false;
        return true;
    },
    function ready()
    {
        local r=this.m.Root;
        if(r==null || this.m.Frozen) return false;
        if(r.coopNativeSessionSeed()!=this.m.Seed || r.coopNativeLocalPartyId()!=this.m.Role)
        {
            this.m.Frozen=true;
            return false;
        }
        local link=r.coopNativePeerLink();
        if(link!="LIVE")
        {
            if(this.m.Armed) this.m.Frozen=true;
            return false;
        }
        if(!this.m.Armed)
        {
            if(r.coopNativeArmApplicationLane("BB-COOP-APPLICATION-LANE-1")!="READY") return false;
            this.m.Armed=true;
        }
        return true;
    },
    function body(_s,_limit)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>_limit || _s=="UNAVAILABLE") return false;
        foreach(c in _s) if(c<32 || c>126) return false;
        return true;
    },
    function publish(_name,_message)
    {
        local ch=this.route(_name);
        if(ch==null || !this.body(_message,ch=="c" ? 898:900) || !this.ready()) return null;
        if((_name=="invitation" || _name=="w") && this.m.Role!="party_A") return null;
        local packet=ch=="c" ? (_name=="invitation" ? "I|":"A|")+_message:_message;
        local reply=this.m.Root.coopNativePublishApplication(ch+"|"+packet);
        return typeof reply=="string" && reply.find("QUEUED:")==0 &&
            this.decimal(reply.slice(7),false) ? reply.slice(7):null;
    },
    function acked(_name)
    {
        local ch=this.route(_name);
        if(ch==null || !this.ready()) return "0";
        local reply=this.m.Root.coopNativeApplicationAcked(ch);
        return this.decimal(reply,true) ? reply:"0";
    },
    function take(_name)
    {
        local ch=this.route(_name);
        if(ch==null || !this.ready()) return "UNAVAILABLE";
        if(ch!="c") return this.m.Root.coopNativeTakeApplication(ch);
        local m=this.m.Inbox, answer=m[_name];
        if(answer!=null)
        {
            m[_name]=null;
            return answer;
        }
        // One owner drains the native contract FIFO. Do not advance it while
        // another controller still has one ordered message to consume.
        if(m.invitation!=null || m.activation!=null) return "UNAVAILABLE";
        local row=this.m.Root.coopNativeTakeApplication(ch);
        if(row=="UNAVAILABLE") return row;
        if(typeof row!="string" || row.len()<3 || row[1]!=124 ||
            (row[0]!=73 && row[0]!=65) || !this.body(row.slice(2),898))
        {
            this.m.Frozen=true;
            return "UNAVAILABLE";
        }
        local which=row[0]==73 ? "invitation":"activation";
        if(which=="invitation" && this.m.Role!="party_B")
        {
            this.m.Frozen=true;
            return "UNAVAILABLE";
        }
        if(which==_name) return row.slice(2);
        m[which]=row.slice(2);
        return "UNAVAILABLE";
    }
};
