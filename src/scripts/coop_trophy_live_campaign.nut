// One confirmed location battle, one authenticated shared loot screen.
// Save auditing is supplied by the campaign; this driver does not infer a
// disk commit from transport, an in-memory receipt, or saveCampaign().
this.coop_trophy_live_campaign <- {
    m={Root=null,State=null,Runtime=null,Flags=null,Verified=null,Reader=null},
    function start(_root,_tactical,_state,_verifyCampaign,_disk)
    {
        local m=this.m;
        if(m.Root!=null || _root==null || _tactical==null || _state==null ||
            typeof _verifyCampaign!="function" || typeof _disk!="function" ||
            !("CoopLiveApplicationMux" in _root) ||
            !("LocationResult" in _state) || !("NativeLocationLoot" in _state) || !("Flow" in _state))
            return false;
        local mux=_root.CoopLiveApplicationMux, flags=_tactical.World.Statistics.getFlags(),
            role=_root.coopNativeLocalPartyId(), seed=_root.coopNativeSessionSeed(),
            battle=_state.Encounter, proof=_tactical.new("scripts/coop_item_trophy_receipt");
        if(!mux.ready() || role!=_state.Role || _state.LocationResult==null ||
            _state.NativeLocationLoot==null || _state.Flow==null ||
            !_state.Flow.m.Closed || _state.Flow.m.Result==null ||
            _state.NativeLocationLoot.m.ItemsWritten || !_verifyCampaign(seed,role,flags)) return false;
        local rt=_tactical.new("scripts/coop_trophy_live_runtime"),
            gate=function(){ return mux.ready() && _verifyCampaign(seed,role,flags) &&
                _state.LocationResult!=null && !_state.NativeLocationLoot.m.ItemsWritten; };
        local journal={
            verifiedStock=gate,
            readPrior=function(key,r){
                if(key!=seed+":"+battle || r!=role || !gate()) return null;
                return proof.readFlagPrior(flags,seed,battle,role);
            },
            readDiskPair=function(scope,seq){return _disk(scope,seq);},
            readCommitted=function(scope){
                if(!("CoopTrophyDeposit" in _state) || _state.CoopTrophyDeposit.m.Receipt==null) return null;
                return _state.CoopTrophyDeposit.m.Receipt.readCommitted(scope);
            }
        };
        if(!rt.start(_root,_tactical,_state,mux,journal) ||
            !proof.configure(rt.m.Commands,rt.m.Codec,@(s,q,f,c) false,@(s,q) null)) return false;
        m.Root=_root;m.State=_state;m.Runtime=rt;m.Flags=flags;
        return true;
    },
    function tick(_root,_tactical,_state)
    {
        local m=this.m;
        if(_root!=m.Root || _state!=m.State || m.Runtime==null) return "FROZEN";
        local s=m.Runtime.tick();
        if(s=="FROZEN" || m.Runtime.m.Life.m.Active!=null && m.Runtime.m.Life.m.Active.Status=="FROZEN")
            return "FROZEN";
        if(s=="STOCK") return m.Runtime.stockExit() ? "READY":"FROZEN";
        if(s!="SHARED") return "WAIT";
        if("CoopTrophyDeposit" in _state)
        {
            local prior=_state.CoopTrophyDeposit;
            return prior.m.State=="READY" && prior.m.Runtime==m.Runtime ? "READY":"FROZEN";
        }
        local d=_tactical.new("scripts/coop_trophy_live_deposit");
        if(!d.prime(_root,_state,m.Runtime,_tactical.Stash,m.Flags)) return "FROZEN";
        _state.CoopTrophyDeposit <- d;
        return "READY";
    }
};