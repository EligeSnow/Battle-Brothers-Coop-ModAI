// Native shared trophy screen driver for coop_item_trophy_lifecycle.
// Only stock result-window callbacks create intents; no fixture click path.
this.coop_item_trophy_screen_driver <- {
    m={Root=null,Tactical=null,State=null,C=null,Provider=null,Binder=null,Stash=null,
        Plans=null,Source=null,PhaseSeen=false,ScreenSince=null,Status="OFF",Refusal="not-configured"},

    function matches(_root,_state)
    {
        local c=this.m.C;
        return c!=null && _root==this.m.Root && _state==this.m.State &&
            ("CoopScopedNative" in _root) && _root.CoopScopedNative==_state &&
            _root.coopNativePeerLink()=="LIVE" && _root.coopNativeSessionSeed()==c.Scope.Seed &&
            _root.coopNativeLocalPartyId()==c.Scope.Role &&
            _state.Role==c.Scope.Role && _state.Encounter==c.Scope.Battle && _state.Opponent==c.Scope.Site &&
            _state.Flow.m.Closed && _state.Flow.m.Result==c.Scope.Victory;
    },

    function configure(_root,_tactical,_state,_cfg)
    {
        if(this.m.Status!="OFF" || _root==null || _tactical==null ||
           _state==null || typeof _cfg!="table") return false;
        foreach(k in ["Scope","Document","Codec","Commands","Captured","StageExit"])
            if(!(k in _cfg)) return false;
        local s=_cfg.Scope;
        if(typeof s!="table" || typeof _cfg.StageExit!="function" || _cfg.Codec==null ||
           !_cfg.Codec.m.Ready || _cfg.Commands==null || typeof _cfg.Document!="string" ||
           _cfg.Document.len()>900 || !("LocationResult" in _state) || !("Flow" in _state)) return false;
        foreach(k in ["Seed","Battle","Site","Role","Victory"])
            if(!(k in s)) return false;
        if(!_cfg.Commands.key(s.Seed,s.Battle,s.Site) || (s.Role!="party_A" && s.Role!="party_B"))
            return false;
        local rows=_cfg.Codec.decode(s.Seed,s.Battle,s.Site,_cfg.Document), host=s.Role=="party_A", source=[];
        if(rows==null || rows.len()<1 || rows.len()>32 || host!=(_cfg.Captured!=null)) return false;
        if(host)
        {
            if(!("NativeLocationLoot" in _state) || _state.NativeLocationLoot.m.ItemsWritten ||
               _state.NativeLocationLoot.m.Captured==null || !("Objects" in _cfg.Captured) ||
               !("Rows" in _cfg.Captured) || typeof _cfg.Captured.Objects!="array" ||
               _cfg.Codec.encode(s.Seed,s.Battle,s.Site,_cfg.Captured.Rows)!=_cfg.Document) return false;
            local actual=_state.NativeLocationLoot.m.Captured.Items;
            if(typeof actual!="array" || actual.len()!=rows.len() || _cfg.Captured.Objects.len()!=actual.len())
                return false;
            foreach(i,obj in actual)
                if(obj==null || obj!=_cfg.Captured.Objects[i] || !_cfg.Codec.matches(_cfg.Codec.m.Sense(obj),rows[i]))
                    return false;
            source=clone actual;
        }
        local stash=_tactical.World.Assets.getStash();
        if(stash==null) return false;
        local projection=this.new("scripts/coop_item_claim_projection_wire");
        if(!projection.configure(_cfg.Commands)) return false;
        local driver=this, binder=this.new("scripts/coop_item_claim_live_bind");
        local provider=this.new("scripts/coop_item_claim_native_provider");
        this.m.Root=_root;this.m.Tactical=_tactical;this.m.State=_state;
        this.m.C={Scope=clone s,Doc=_cfg.Document,Codec=_cfg.Codec,Commands=_cfg.Commands,
                  StageExit=_cfg.StageExit,Rows=rows};
        this.m.Stash=stash;this.m.Provider=provider;this.m.Binder=binder;this.m.Plans={};
        if(host) this.m.Source={Objects=source,Rows=rows};
        this.m.Refusal="bind-configure";
        if(!this.matches(_root,_state) || !binder.configureProduction({
            Role=s.Role,Seed=s.Seed,Battle=s.Battle,Site=s.Site,Codec=_cfg.Codec,Commands=_cfg.Commands,
            OwnedObjects=source,Capacity=this.capacity.bindenv(this),Stage=this.stage.bindenv(this)
        }))
        {this.freeze();return false;}
        this.m.Refusal="native-provider-configure";
        if(!provider.configureProduction(_root,{
            Role=s.Role,Seed=s.Seed,Battle=s.Battle,Site=s.Site,Codec=_cfg.Codec,Commands=_cfg.Commands,
            Projection=projection,Manifest=host ? _cfg.Document : null,
            Bind=function(t, st, doc, received, emit, publish){
                if(doc!=driver.m.C.Doc || !driver.matches(_root,st) || t!=_tactical) return null;
                return binder.bind(t,st,doc,received,emit,publish);
            },
            Now=function(){return _tactical.Time.getRealTimeF();},
            HandOff=this.handoff.bindenv(this)
        }))
        {this.freeze();return false;}
        this.m.Status="WAIT";this.m.Refusal="none";
        return true;
    },

    function capacity(_role,_serial)
    {
        local c=this.m.C;
        if(!this.matches(this.m.Root,this.m.State) || typeof _serial!="integer" ||
            _serial<1 || _serial>c.Rows.len() || (_role!="party_A" && _role!="party_B")) return null;
        // The remote owner independently checks their real native stash
        // before any stage is accepted. Nothing here deposits an item.
        if(_role!=c.Scope.Role) return true;
        local free=this.available();
        return free<0 ? null : free>0;
    },

    function available()
    {
        local stash=this.m.Stash;
        if(stash==null || stash!=this.m.Tactical.World.Assets.getStash()) return -1;
        local slots=stash.isResizable() ? 32 : stash.getNumberOfEmptySlots();
        if(typeof slots!="integer" || slots<0) return -1;
        local remaining=slots-this.m.Plans.len();
        return remaining<0 ? 0 : remaining;
    },

    function stage(_grant)
    {
        if(!this.matches(this.m.Root,this.m.State) || !this.checkScreen() || !this.m.PhaseSeen || this.m.Status!="WAIT" ||
            typeof _grant!="table" || !("Token" in _grant) || typeof _grant.Token!="string" ||
            _grant.Token in this.m.Plans) return null;
        local c=this.m.C, s=c.Scope, free=this.available();
        if(free<0) return null;
        if(free==0) return {Code="VERIFIED_NO_WRITE"};
        local item=c.Codec.prepareGranted(s.Seed,s.Battle,s.Site,c.Doc,s.Role,_grant,free,this.m.Source);
        if(item==null || item.Object==null || item.Serial!=_grant.Serial) return null;
        local plan={Object=item.Object,Serial=item.Serial};
        this.m.Plans[_grant.Token] <- plan;
        return {Code="COMMITTED",Plan=plan};
    },

    function confirmedPlayerLeave(_root,_state)
    {
        if(!this.matches(_root,_state) || !this.m.PhaseSeen || this.m.Status=="FROZEN") return false;
        local p=this.m.Provider, phase=p.m.Phase;
        if(phase==null || phase!=this.m.Binder.m.Phase || phase.m.C.Ui.m.Pending!=null ||
           !phase.m.C.Ui.m.Closed || phase.m.LeaveNonce!=65) return false;
        return phase.canExit(true,p.m.BothAck);
    },

    function handoff(_root,_state,_plans)
    {
        local p=this.m.Provider;
        if(!this.confirmedPlayerLeave(_root,_state) || p.m.Phase==null || !p.m.Phase.m.PlansExposed ||
            typeof _plans!="array" || _plans.len()!=this.m.Plans.len()) return false;
        foreach(row in _plans)
            if(!(row.Token in this.m.Plans) || this.m.Plans[row.Token]!=row.Plan) return false;
        return this.m.C.StageExit(_root,_state,_plans)==true;
    },

    function confirmedHandoffs(_root,_state)
    {
        if(!this.confirmedPlayerLeave(_root,_state)) return false;
        local p=this.m.Provider;
        return p.m.Status=="READY" && p.m.Handed && p.m.PeerHanded && p.m.HandoffAck &&
            p.m.Flight==null && p.m.Queue.len()==0;
    },

    function freeze()
    {
        this.m.Status="FROZEN";
        local p=this.m.Provider;
        if(p!=null)
        {
            p.freeze();
            if(p.m.Phase!=null) p.m.Phase.m.C.Ui.m.Closed=true;
        }
        return "FROZEN";
    },

    function checkScreen()
    {
        local p=this.m.Provider, tactical=this.m.Tactical;
        if(p.m.Phase==null) return true;
        local now=tactical.Time.getRealTimeF(), screen=tactical.m.TacticalCombatResultScreen;
        if(screen!=null && screen.m.CoopClaimScreen==p.m.Phase.m.C.Ui &&
           screen.isVisible() && !screen.isAnimating())
        {
            this.m.PhaseSeen=true;return true;
        }
        if(this.m.PhaseSeen)
            return p.m.Phase.m.C.Ui.m.Closed; // intentional Leave may hide window
        if(this.m.ScreenSince==null) this.m.ScreenSince=now;
        if(now-this.m.ScreenSince>12.0) {this.m.Refusal="native-screen-timeout";return false;}
        return true;
    },

    function tick(_root,_state)
    {
        if(this.m.Status=="FROZEN") return "FROZEN";
        if(!this.matches(_root,_state)) {this.m.Refusal="scope-or-link";return this.freeze();}
        try
        {
            if(!this.checkScreen()) return this.freeze();
            local p=this.m.Provider, code=p.tick(_root,this.m.Tactical,_state);
            if(code=="FROZEN")
            {
                this.m.Refusal=this.m.Binder.m.Refusal=="none" ? "transport-or-handoff" : this.m.Binder.m.Refusal;
                return this.freeze();
            }
            if(!this.checkScreen()) return this.freeze();
            if(code=="READY")
            {
                if(!this.confirmedHandoffs(_root,_state)) {this.m.Refusal="paired-handoff";return this.freeze();}
                this.m.Status="READY";
                return "READY";
            }
            if(code!="WAIT") {this.m.Refusal="provider-status";return this.freeze();}
            return "WAIT";
        }
        catch(_)
        {
            this.m.Refusal="exception";
            return this.freeze();
        }
    }
};
