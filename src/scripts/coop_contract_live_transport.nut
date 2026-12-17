// Contract-specific adapter over the live application mux. The legacy names
// exist only inside this facade for the existing verified acceptance provider;
// no QA member is installed in the game's global table.
this.coop_contract_live_transport <- {
    m={Root=null,Mux=null,Endpoint=null,Out="0",Sent=0,Seen="0",Retired=null},
    function setup(_root,_mux)
    {
        if(this.m.Root!=null || _root==null || _mux==null) return false;
        foreach(k in ["coopNativeLocalPartyId","coopNativeSessionSeed","coopNativeWorldPhase",
            "coopNativePeerLink","coopNativeEncounterSnapshot"])
            if(!(k in _root)) return false;
        this.m.Root=_root;this.m.Mux=_mux;this.m.Retired={};
        local self=this;
        this.m.Endpoint={
            coopNativeLocalPartyId=function(){return _root.coopNativeLocalPartyId();},
            coopNativeSessionSeed=function(){return _root.coopNativeSessionSeed();},
            coopNativeWorldPhase=function(){return _root.coopNativeWorldPhase();},
            coopNativePeerLink=function(){return _root.coopNativePeerLink();},
            coopNativeEncounterSnapshot=function(){return _root.coopNativeEncounterSnapshot();},
            coopNativeArmApplicationLaneQA=function(marker){
                return marker=="BB-COOP-APPLICATION-LANE-QA-1" && _mux.ready() ? "READY":"REJECT";
            },
            coopNativePublishApplicationQA=function(doc){
                if(typeof doc!="string" || doc.find("c|")!=0) return "REJECT";
                local sent=_mux.publish("activation",doc.slice(2));
                if(sent==null) return "REJECT";
                self.m.Out=sent;return "QUEUED:"+sent;
            },
            coopNativeTakeApplicationQA=function(ch){
                return ch=="c" ? _mux.take("activation"):"UNAVAILABLE";
            },
            coopNativeApplicationAckedQA=function(ch){
                return ch=="c" ? _mux.acked("activation"):"0";
            }
        };
        return true;
    },
    function activationEndpoint(_root)
    {
        return _root==this.m.Root ? this.m.Endpoint:null;
    },
    function isAtLeast(_v,_old)
    {
        return _v.len()!=_old.len() ? _v.len()>_old.len():_v>=_old;
    },
    function freshOffer()
    {
        local m=this.m;
        if(m.Root==null || m.Root.coopNativeLocalPartyId()!="party_A" || !m.Mux.ready() ||
            m.Sent>=2147483647 || !this.isAtLeast(m.Mux.acked("invitation"),m.Out)) return null;
        local n=(++m.Sent).tostring();
        return {Offer=n,Revision=n,Nonce=n};
    },
    function publishOffer(_body)
    {
        local m=this.m;
        if(m.Root==null || typeof _body!="string" || _body.find("NPSB1;rev=0;SHARED_BANDITS_OFFER1;")!=0)
            return false;
        local ack=m.Mux.publish("invitation",_body);
        if(ack==null) return false;
        m.Out=ack;return true;
    },
    function takeOffer()
    {
        return this.m.Root==null || this.m.Root.coopNativeLocalPartyId()!="party_B" ?
            "UNAVAILABLE":this.m.Mux.take("invitation");
    },
    function rememberInvitation(_p)
    {
        local m=this.m;
        if(m.Root==null || m.Root.coopNativeLocalPartyId()!="party_B" || typeof _p!="table") return false;
        foreach(k in ["Seed","Revision","Nonce","Offer"]) if(!(k in _p)) return false;
        if(_p.Seed!=m.Root.coopNativeSessionSeed() || typeof _p.Revision!="string" ||
            _p.Offer!=_p.Revision || _p.Nonce!=_p.Revision || _p.Revision==m.Seen ||
            !this.isAtLeast(_p.Revision,m.Seen)) return false;
        m.Seen=_p.Revision;return true;
    },
    function retireAttempt(_p)
    {
        local m=this.m;
        if(m.Root==null || typeof _p!="table" || !("Revision" in _p) ||
            !m.Mux.ready() || !this.isAtLeast(m.Mux.acked("activation"),m.Out) ||
            _p.Revision in m.Retired) return false;
        // A later valid invitation stays queued in its separate logical inbox.
        // Old activation messages cannot match the new invite signature.
        local old=m.Mux.take("activation");
        if(old!="UNAVAILABLE") return false;
        m.Retired[_p.Revision] <- true;return true;
    }
};
