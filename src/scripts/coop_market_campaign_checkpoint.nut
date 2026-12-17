// Saved market data belongs to the same approved frontier as the role save.
this.coop_market_campaign_checkpoint <- {
    m={Reason="none"},
    function refuse(_why){this.m.Reason=_why;return false;},
    function seq(_root,_frontier,_wire)
    {
        if(typeof _frontier!="string" || _frontier.len()>145 || _wire==null) return null;
        local parts=_wire.split(_frontier,59);
        if(parts.len()!=7 || parts[0]!="F1" || parts[1]!="seed="+_root.coopNativeSessionSeed() ||
            parts[2].find("seq=")!=0 || parts[3].find("tick=")!=0 ||
            parts[4].find("roster=")!=0 || parts[5].find("command=")!=0 ||
            parts[6].find("host=")!=0) return null;
        return _wire.number(parts[2].slice(4),"2147483647");
    },
    function afterSaveVote(_agreed,_wire)
    {
        local p=_wire.split(_agreed,59);
        if(p.len()!=7 || p[5].find("command=")!=0) return null;
        local command=_wire.number(p[5].slice(8),"2147483646",true);
        if(command==null) return null;
        // The guest's authenticated SAVE_READY vote is one tactical document.
        // After the host accepts it, precisely this revision is consumed.
        // The agreed world, tick, roster and host streams must stay identical.
        return p[0]+";"+p[1]+";"+p[2]+";"+p[3]+";"+p[4]+";command="+(command+1)+";"+p[6];
    },
    function record(_root,_world,_runtime,_agreement,_seq)
    {
        this.m.Reason="none";
        if(_runtime==null || typeof _agreement!="table" || !("Allowed" in _agreement) ||
            _agreement.Allowed!=true || !("Frontier" in _agreement) || !("World" in _agreement))
            return this.refuse("no-consent");
        local flags=_world.Statistics.getFlags(), role=_root.coopNativeLocalPartyId(),
            seed=_root.coopNativeSessionSeed(), n=this.seq(_root,_agreement.Frontier,_runtime.m.Wire);
        if(n==null || n.tostring()!=_seq) return this.refuse("sequence");
        if(_agreement.World!=_root.coopNativeWorldSnapshot()) return this.refuse("world-position");
        if(_root.coopNativeWorldPhase()!="WORLD" || _root.coopNativePeerLink()!="LIVE") return this.refuse("link");
        local confirmed=this.afterSaveVote(_agreement.Frontier,_runtime.m.Wire);
        if(confirmed==null || _root.coopNativeCheckpointTransportStamp()!=confirmed) return this.refuse("transport-frontier");
        local self=this;
        local ok=_runtime.recordCheckpoint(n,function(s,r,q,f){
            if(s!=seed || r!=role || q!=n || f!=flags || !_agreement.Allowed)
                return self.refuse("role-or-flag-identity");
            if(_root.coopNativePeerLink()!="LIVE" || _root.coopNativeWorldPhase()!="WORLD" ||
                _root.coopNativeWorldSnapshot()!=_agreement.World)
                return self.refuse("world-or-link-race");
            if(_root.coopNativeCheckpointTransportStamp()!=confirmed)
                return self.refuse("frontier-race");
            return true;
        });
        if(!ok && this.m.Reason=="none") this.m.Reason="market-state";
        return ok;
    },
    function resumeSpec(_root,_world,_frontier)
    {
        if(!("CoopPreviewResumed" in _root) || !_root.CoopPreviewResumed ||
            _root.coopNativePeerLink()!="LIVE" || _root.coopNativeWorldPhase()!="WORLD") return null;
        local flags=_world.Statistics.getFlags(), seed=_root.coopNativeSessionSeed(),
            role=_root.coopNativeLocalPartyId(),
            codec=this.new("scripts/coop_market_live_wire"), n=this.seq(_root,_frontier,codec);
        if(n==null || !flags.has("BBCoopScopedCheckpointFrontier") ||
            flags.get("BBCoopScopedCheckpointFrontier")!=_frontier ||
            !flags.has("BBCoopMarketCheckpoint1") ||
            flags.get("BBCoopMarketCheckpoint1")!="MCK1;"+seed+";"+role+";"+n) return null;
        return {Role=role,Seed=seed,Seq=n,Flags=flags,Verified=function(){
            return _root.CoopPreviewResumed && _root.coopNativePeerLink()=="LIVE" &&
                _root.coopNativeWorldPhase()=="WORLD" && flags==_world.Statistics.getFlags() &&
                flags.get("BBCoopScopedCheckpointFrontier")==_frontier;
        }};
    }
};