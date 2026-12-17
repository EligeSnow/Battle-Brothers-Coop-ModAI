// Disposable two-client fixture only. No addContract, stock object creation,
// payout, combat, network discovery, or production UI wiring here.
this.coop_shared_bandit_bootstrap_qa <- {
    m={Root=null,World=null,State=null,P=null,Policy=null,Contract=null,Town=null,
       Adapter=null,Overlay=null,Provider=null,Wire=null,Stage="NEW",LastScreen=null,
       PrepSent=null,PeerPrep=false,Money=0,Done=0,Clicks=0},

    function describe(_c)
    {
        if (_c == null || _c.getType() != "contract.drive_away_bandits" || !_c.isValid()) return null;
        local h=_c.getHome();
        if (h == null || h.isNull()) return null;
        local town=h.get(), tile=town.getTile();
        if (tile == null || !town.isEnterable() || !town.isDiscovered() || !town.isAlliedWithPlayer())
            return null;
        local d=null;
        if (_c.isStarted())
        {
            if (_c.getActiveState() == null || _c.getActiveState().ID != "Offer") return null;
            d=this.m.Policy.destination(_c);
        }
        else
        {
            local f=this.m.World.FactionManager.getFactionOfType(this.Const.FactionType.Bandits);
            if (f != null) d=f.getNearestSettlement(tile);
        }
        if (d == null || !d.isAlive() || !d.isDestructible() || d.getTile() == null ||
            d.getFlags().get("IsEventLocation") ||
            ("OnDestroyed" in d.m && d.m.OnDestroyed != null) ||
            ("OnCombatWithPlayerCallback" in d.m && d.m.OnCombatWithPlayerCallback != null)) return null;
        local model=this.new("scripts/coop_location_encounter_plan"), kind=model.kind(d);
        if ((kind != "R" && kind != "C") || model.scene(d,kind) == null) return null;
        return {Type=_c.getType(),Kind=kind,HX=tile.Coords.X,HY=tile.Coords.Y,
            TX=d.getTile().Coords.X,TY=d.getTile().Coords.Y};
    },

    // Return only a UNIQUE matching pre-existing stock offer. Engine-local
    // IDs never leave the client. An unstarted target is a prediction and
    // must be exactly revalidated after the stock town click starts it.
    function findOffer(_key)
    {
        local match=null;
        foreach(c in this.m.World.Contracts.getOpenContracts())
        {
            local obj=this.describe(c);
            if (this.m.Policy.objectiveKey(obj) != _key) continue;
            if (match != null) return null;
            match=c;
        }
        return match;
    },

    function available()
    {
        return this.m.Wire.canUse(this.m.Root,this.m.Root.coopNativeLocalPartyId(),
            this.m.P,this.m.Policy);
    },

    function prepare(_root,_world,_p,_qa)
    {
        if (_qa != "BB-COOP-SHARED-STOCK-BOOTSTRAP-QA-1" || this.m.Stage != "NEW" ||
            _root == null || _world == null || _world.State == null || _p == null ||
            _world.Contracts.getActiveContract() != null || _world.Assets.getBusinessReputation() >= 500)
            return false;
        this.m.Root=_root;
        this.m.World=_world;
        this.m.State=_world.State;
        this.m.Wire=this.new("scripts/coop_shared_bandit_contract_wire");
        this.m.Policy=this.new("scripts/coop_shared_bandit_contract");
        this.m.Policy.m=clone this.m.Policy.m;
        if (!this.m.Policy.configure(_p.Seed,_p.Offer,_root.coopNativeLocalPartyId(),_p.Objective) ||
            !this.m.Wire.canUse(_root,_root.coopNativeLocalPartyId(),_p,this.m.Policy)) return false;
        this.m.P=clone _p;
        this.m.P.Objective=clone _p.Objective;
        local c=this.findOffer(_p.Key);
        if (c == null) return false;
        this.m.Contract=c;
        this.m.Town=c.getHome().get();
        this.m.Adapter=this.new("scripts/coop_shared_bandit_acceptance");
        this.m.Overlay=this.new("scripts/coop_shared_bandit_event_overlay");
        this.m.Provider=this.new("scripts/coop_shared_bandit_application_provider");
        this.m.Adapter.m=clone this.m.Adapter.m;
        this.m.Overlay.m=clone this.m.Overlay.m;
        this.m.Provider.m=clone this.m.Provider.m;
        if (!this.m.Provider.open(_root,this.m.P,this.m.Policy,this.m.Adapter)) return false;
        this.m.Stage="ENTER_TOWN";
        return true;
    },

    function fail(_reason)
    {
        this.m.Provider.abort();
        this.m.Stage="REFUSED";
        this.logInfo("COOP_SHARED_STOCK_BOOTSTRAP_REFUSED reason="+_reason);
        return this.m.Stage;
    },

    function prepText(_role)
    {
        return "CAB1;preflight=1;role="+_role+this.m.Wire.signature(this.m.P);
    },

    function tick()
    {
        local m=this.m;
        if (m.Stage=="NEW") return m.Stage;
        if (m.Stage=="REFUSED") {m.Provider.tick(); return m.Stage;}
        if (!this.available()) return this.fail("scope");
        local world=m.State, mgr=m.World.Contracts, event=world.getEventScreen(), townScreen=world.m.WorldTownScreen;
        if (m.Stage=="ENTER_TOWN")
        {
            if (world.getMenuStack().hasBacksteps()) return m.Stage;
            local player=world.getPlayer(), tile=m.Town.getTile();
            player.setPath(null);
            player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            if (!world.enterLocation(m.Town)) return this.fail("town");
            m.Stage="OPEN_CONTRACT";
            return m.Stage;
        }
        if (m.Stage=="OPEN_CONTRACT")
        {
            if (!townScreen.isVisible() || townScreen.isAnimating() || event.isVisible() || event.isAnimating()) return m.Stage;
            if (world.getCurrentTown() == null || world.getCurrentTown().getID() != m.Town.getID() ||
                this.findOffer(m.P.Key) != m.Contract) return this.fail("offer");
            m.Stage="NEGOTIATE";
            townScreen.onContractClicked(m.Contract.getID());
            return m.Stage;
        }
        if (m.Stage=="NEGOTIATE" || m.Stage=="OVERVIEW")
        {
            if (event.isAnimating() || !event.isVisible()) return m.Stage;
            local screen=m.Contract.m.ActiveScreen;
            if (mgr.getActiveContract() != null || mgr.m.LastShown != m.Contract || screen == null ||
                m.Policy.objectiveKey(this.describe(m.Contract)) != m.P.Key) return this.fail("actual-target");
            if (screen.ID != "Overview")
            {
                if (m.Stage=="OVERVIEW" || screen.Options.len()==0 ||
                    ["Intro","Task","TaskSouthern","Negotiation"].find(screen.ID)==null) return this.fail("screen");
                if (screen.ID != m.LastScreen && m.Clicks < 5)
                {
                    m.LastScreen=screen.ID;
                    ++m.Clicks;
                    event.onButtonPressed(0);
                }
                return m.Stage;
            }
            m.Stage="OVERVIEW";
            local role=m.Root.coopNativeLocalPartyId(), peer=role=="party_A"?"party_B":"party_A";
            if (!m.PeerPrep)
            {
                local doc=m.Root.coopNativeTakeApplicationQA("c");
                if (doc == m.Provider.document(peer,"abort")) return this.fail("peer-abort");
                if (doc == this.prepText(peer)) m.PeerPrep=true;
            }
            if (m.PrepSent == null)
            {
                local res=m.Root.coopNativePublishApplicationQA("c|"+this.prepText(role));
                if (typeof res != "string" || res.find("QUEUED:") != 0 ||
                    !m.Wire.positive(res.slice(7),"18446744073709551615")) return m.Stage;
                m.PrepSent=res.slice(7);
            }
            if (!m.PeerPrep || !m.Provider.decimalAtLeast(m.Root.coopNativeApplicationAckedQA("c"),m.PrepSent))
                return m.Stage;
            local self=this;
            local offer={World=m.World,Runtime=m.Root,Contract=m.Contract,Policy=m.Policy,Adapter=m.Adapter,
                         Frontier=function(){return self.available();}};
            // This is an explicit QA action using the real local UI adapter
            // and unaltered stock Contracts.processInput, not a human click.
            local data=m.Overlay.decorate(event,event.convertEventToUIData(m.Contract),m.Contract,offer,
                "Accept as a shared contract (QA)");
            if (m.Overlay.m.Binding == null || data == null) return this.fail("opt-in");
            m.Money=m.World.Assets.getMoney();
            m.Done=mgr.getContractsDone();
            m.Overlay.dispatch(event,m.Overlay.m.Binding.Id,event.onButtonPressed,mgr.processInput);
            if (m.Adapter.m.LocalChoice == null || mgr.getActiveContract() != m.Contract ||
                m.World.Assets.getMoney() != m.Money+m.Contract.m.Payment.getInAdvance() ||
                mgr.getContractsDone() != m.Done) return this.fail("stock-activation");
            this.logInfo("COOP_SHARED_STOCK_BOOTSTRAP_RUNNING role="+role+" objective="+m.P.Key);
            m.Stage="BARRIER";
            return m.Stage;
        }
        if (m.Stage=="BARRIER" || m.Stage=="READY")
        {
            local status=m.Provider.tick();
            if (status=="CLOSED") return this.fail("barrier");
            if (status=="ADMIT_READY")
            {
                if (m.Stage!="READY") this.logInfo("COOP_SHARED_STOCK_BOOTSTRAP_READY role="+m.Root.coopNativeLocalPartyId()+
                    " objective="+m.P.Key);
                m.Stage="READY";
            }
            else m.Stage="BARRIER";
        }
        return m.Stage;
    }
};

