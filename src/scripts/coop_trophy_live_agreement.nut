// Agrees on exactly one real-stock result proposal before handing lane t
// to the result screen. An ACK alone cannot approve a different item list.
this.coop_trophy_live_agreement <- {
    m={Root=null,Mux=null,Scope=null,Validate=null,Role=null,Body=null,Sent=null,Stage="OFF"},
    function configure(_root,_mux,_scope,_hostBody,_validate)
    {
        if(this.m.Stage!="OFF" || _root==null || _mux==null || typeof _scope!="table" ||
            typeof _validate!="function" || !_mux.ready()) return false;
        foreach(k in ["Role","Seed","Battle","Site","Victory"]) if(!(k in _scope)) return false;
        local r=_root.coopNativeLocalPartyId();
        if((r!="party_A" && r!="party_B") || _scope.Role!=r ||
            _scope.Seed!=_root.coopNativeSessionSeed() ||
            (r=="party_A" ? !_validate(_scope,_hostBody) : _hostBody!=null)) return false;
        this.m.Root=_root;this.m.Mux=_mux;this.m.Scope=clone _scope;
        this.m.Validate=_validate;this.m.Role=r;this.m.Body=_hostBody;
        this.m.Stage=r=="party_A"?"OFFER":"WAIT_OFFER";
        return true;
    },
    function freeze()
    {
        this.m.Stage="FROZEN";return this.m.Stage;
    },
    function tick(_scope)
    {
        local m=this.m,s=m.Scope;
        if(m.Stage=="OFF" || m.Stage=="FROZEN") return m.Stage;
        if(s==null || _scope==null || _scope.Role!=s.Role || _scope.Seed!=s.Seed ||
            _scope.Battle!=s.Battle || _scope.Site!=s.Site || _scope.Victory!=s.Victory ||
            !m.Mux.ready()) return this.freeze();
        if(m.Stage=="READY") return m.Stage;
        if(m.Stage=="OFFER")
        {
            m.Sent=m.Mux.publish("t",m.Body);
            if(m.Sent!=null) m.Stage="WAIT_ECHO";
            return m.Stage;
        }
        if(m.Stage=="WAIT_OFFER")
        {
            local text=m.Mux.take("t");
            if(text=="UNAVAILABLE") return m.Stage;
            if(!m.Validate(s,text)) return this.freeze();
            m.Body=text;m.Stage="ECHO";
        }
        if(m.Stage=="ECHO")
        {
            m.Sent=m.Mux.publish("t",m.Body);
            if(m.Sent!=null) m.Stage="WAIT_COMMIT";
            return m.Stage;
        }
        if(m.Stage=="WAIT_ECHO")
        {
            if(m.Mux.acked("t")!=m.Sent) return m.Stage;
            local echo=m.Mux.take("t");
            if(echo=="UNAVAILABLE") return m.Stage;
            if(echo!=m.Body) return this.freeze();
            m.Stage="COMMIT";
        }
        if(m.Stage=="COMMIT")
        {
            m.Sent=m.Mux.publish("t",m.Body);
            if(m.Sent!=null) m.Stage="WAIT_DELIVERY";
            return m.Stage;
        }
        if(m.Stage=="WAIT_COMMIT")
        {
            if(m.Mux.acked("t")!=m.Sent) return m.Stage;
            local confirm=m.Mux.take("t");
            if(confirm=="UNAVAILABLE") return m.Stage;
            if(confirm!=m.Body) return this.freeze();
            m.Stage="READY";
        }
        else if(m.Stage=="WAIT_DELIVERY" && m.Mux.acked("t")==m.Sent) m.Stage="READY";
        return m.Stage;
    }
};
