// Opt-in QA bootstrap. The temporary world-return overlay must be staged
// before arming this; no normal installation calls it.
this.coop_item_claim_location_qa <- {
    m={Provider=null,Scope=null,Stock=null,Plans={},Closed=false,UseFixtureItems=false,Configured=false, PhaseWitness=false, Where="enter", ScreenWait=null},

    function configure(_marker,_fixtureItems=false)
    {
        if(this.m.Configured || this.m.Scope!=null || typeof _fixtureItems!="bool" ||
           _marker!="BB-COOP-ITEM-CLAIM-LOCATION-QA-1") return false;
        this.m.UseFixtureItems=_fixtureItems; this.m.Configured=true;
        return true;
    },

    function checkScope(_root,_state,_seed,_battle,_site,_role,_stash)
    {
        if(_root.coopNativePeerLink()!="LIVE" || _root.coopNativeSessionSeed()!=_seed ||
           _root.coopNativeLocalPartyId()!=_role || !("CoopScopedNative" in _root) ||
           _root.CoopScopedNative!=_state || _state.Role!=_role || _state.Encounter!=_battle ||
           _state.Opponent!=_site || !_state.Flow.m.Closed || _state.Flow.m.Result==null ||
           _stash==null) return false;
        local snapshot=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        return snapshot!=null && snapshot.A.Id=="0" && snapshot.B.Id=="0";
    },

    function capacity(_stash)
    {
        local n=_stash.isResizable() ? 32 : _stash.getNumberOfEmptySlots();
        return this.Math.max(0,n-this.m.Plans.len());
    },

    function start(_root,_state,_tactical)
    {
        if(_state==null || !("LocationResult" in _state) || !("NativeLocationLoot" in _state) ||
            !("Flow" in _state) || !("Role" in _state)) return false;
        this.m.Where="scope";
        local self=this, role=_state.Role, seed=_root.coopNativeSessionSeed();
        local battle=_state.Encounter, site=_state.Opponent, stash=_tactical.Stash;
        if(!this.checkScope(_root,_state,seed,battle,site,role,stash)) return false;
        local owned=[], manifest=null, captured=null;
        if(role=="party_A")
        {
            local native=_state.NativeLocationLoot;
            if(native.m.Captured==null || native.m.ItemsWritten) return false;
            owned=native.m.Captured.Items;
            if(this.m.UseFixtureItems)
            {
                // Only an explicit isolated scene exercises two known types.
                // Supplies and victory still come from the real encounter.
                local stick=_tactical.new("scripts/items/weapons/wooden_stick");
                local spear=_tactical.new("scripts/items/weapons/militia_spear");
                if(stick==null || spear==null) return false;
                owned=[stick,spear];
            }
        }
        this.m.Where="stock-constructor";
        local stock=_tactical.new("scripts/coop_item_claim_stock_factory");
        local codec=_tactical.new("scripts/coop_item_trophy_split");
        local command=_tactical.new("scripts/coop_item_claim_wire");
        local projection=_tactical.new("scripts/coop_item_claim_projection_wire");
        local binder=_tactical.new("scripts/coop_item_claim_live_bind");
        local provider=_tactical.new("scripts/coop_item_claim_native_provider");
        this.m.Where="stock-configure";
        if(!stock.configure("BB-COOP-ITEM-CLAIM-STOCK-GOG-15015-QA-1",
            function(path){return _tactical.new(path);},_tactical.IO,_tactical.Const)) return false;
        this.m.Where="stock-codec";
        if(!stock.configureCodec(codec))
        {
            this.m.Where+=":"+stock.m.Refusal;
            return false;
        }
        this.m.Where="projection-configure";
        if(!projection.configure(command)) return false;
        if(role=="party_A")
        {
            this.m.Where="stock-capture";
            captured=codec.capture(owned);
            if(captured==null) return false;
            this.m.Where="stock-manifest";
            manifest=codec.encode(seed,battle,site,captured.Rows);
            if(manifest==null || captured.Rows.len()==0 || manifest.len()>900) return false;
        }
        local boardDoc=manifest;
        local capacity=function(owner,serial) {
            // Remote success depends on the receiver's native preflight below;
            // this side cannot infer the other player's free inventory slots.
            return owner!=role || self.capacity(stash)>0;
        };
        local stage=function(grant) {
            local free=self.capacity(stash);
            if(free==0) return {Code="VERIFIED_NO_WRITE"};
            local row=codec.prepareGranted(seed,battle,site,boardDoc,role,grant,free,captured);
            if(row==null || row.Object==null || grant.Token in self.m.Plans) return null;
            local plan={Object=row.Object,Serial=row.Serial};
            self.m.Plans[grant.Token] <- plan;
            return {Code="COMMITTED",Plan=plan};
        };
        this.m.Where="binder-configure";
        if(!binder.configure("BB-COOP-ITEM-CLAIM-LIVE-BIND-QA-1",{
            Role=role,Seed=seed,Battle=battle,Site=site,Codec=codec,Commands=command,
            Capacity=capacity,Stage=stage,OwnedObjects=owned
        })) return false;
        this.m.Where="provider-configure";
        if(!provider.configure("BB-COOP-ITEM-CLAIM-NATIVE-QA-1",_root,{
            Role=role,Seed=seed,Battle=battle,Site=site,Codec=codec,Commands=command,
            Projection=projection,Manifest=manifest,
            Bind=function(t,s,doc,rows,emit,publish){
                boardDoc=doc;
                self.m.Where="screen-bind";
                try
                {
                    local bound=binder.bind(t,s,doc,rows,emit,publish);
                    self.m.Where=bound!=null ? "screen-bound" : "screen-bind:"+binder.m.Refusal;
                    return bound;
                }
                catch(e)
                {
                    self.m.Where="screen-bind-exception:"+binder.m.Refusal+":"+e;
                    return null;
                }
            },
            Now=function(){return _tactical.Time.getRealTimeF();},
            HandOff=function(root,state,plans){
                if("CoopTrophyDeposit" in state || provider.m.Phase==null) return false;
                local deposit=_tactical.new("scripts/coop_item_claim_world_deposit");
                local verify=function(s,b,t,r,storage) {
                    return storage==stash && self.checkScope(root,state,s,b,t,r,storage);
                };
                if(!deposit.prime(provider.m.Phase,plans,verify,stash)) return false;
                state.CoopTrophyDeposit <- deposit;
                return true;
            }
        })) return false;
        this.m.Where="provider-tick";
        this.m.Stock=stock;
        this.m.Scope=_state;
        this.m.Provider=provider;
        return true;
    },

    function driveFixtureGesture(_tactical)
    {
        if(!this.m.UseFixtureItems || this.m.Provider.m.Phase==null) return;
        local screen=_tactical.m.TacticalCombatResultScreen;
        if(screen==null || !screen.isVisible() || screen.isAnimating()) return;
        local ui=screen.m.CoopClaimScreen;
        if(ui==null || !ui.m.Open || ui.m.Closed || ui.m.Pending!=null) return;
        if(this.m.Plans.len()!=0)
        {
            screen.onLeaveButtonPressed();
            return;
        }
        foreach(i, item in _tactical.m.CombatResultLoot.getItems())
        {
            if(item==null) continue;
            screen.onSwapItem([i,"tactical-combat-result-screen.found-loot",null,
                "tactical-combat-result-screen.stash"]);
            break;
        }
    },

    function tick(_root,_tactical,_state)
    {
        if(!this.m.Configured || this.m.Closed || (this.m.Scope!=null && this.m.Scope!=_state)) return "FROZEN";
        if(this.m.Provider==null && !this.start(_root,_state,_tactical))
        {
            _tactical.logWarning("COOP_TROPHY_LOCATION_QA_INIT_FAILED role="+_state.Role+" stage="+this.m.Where);
            this.m.Closed=true;
            return "FROZEN";
        }
        local status=this.m.Provider.tick(_root,_tactical,_state);
        if(status=="FROZEN")
            _tactical.logWarning("COOP_TROPHY_LOCATION_QA_PROVIDER_FAILED role="+_state.Role+" stage="+this.m.Where+
                " armed="+this.m.Provider.m.Armed+" received="+this.m.Provider.m.Received);
        if(status=="WAIT" && this.m.Provider.m.Phase!=null && !this.m.PhaseWitness)
        {
            local now=_tactical.Time.getRealTimeF(), screen=_tactical.m.TacticalCombatResultScreen;
            if(screen!=null && screen.isVisible() && !screen.isAnimating())
            {
                this.m.PhaseWitness=true;
                _tactical.logWarning("COOP_TROPHY_NATIVE_SCREEN_READY role="+_state.Role);
            }
            else
            {
                if(this.m.ScreenWait==null) this.m.ScreenWait=now;
                if(now-this.m.ScreenWait>12.0)
                {
                    _tactical.logWarning("COOP_TROPHY_LOCATION_QA_PROVIDER_FAILED role="+_state.Role+" stage=screen-ready-timeout");
                    return this.m.Provider.freeze();
                }
            }
        }
        if(status=="WAIT") this.driveFixtureGesture(_tactical);
        return status;
    }
};
