// Detached co-op contract UI controller; never opens towns or presses stock UI.
// Host advertises an actual visible local Overview; guest must navigate to its
// own matching stock offer. Only the appended real UI button can activate it.
this.coop_shared_bandit_ui_controller <- {
    m={RT=null,World=null,Transport=null,Enabled=false,Policy=null,Wire=null,
       Overlay=null,Adapter=null,Provider=null,Proposal=null,Contract=null,
       Stage="IDLE",Advert=null,Visible=null},

    // Transport supplies an authenticated, exclusive control inbox and a
    // separate logical activation endpoint for the existing provider.
    // ActivationEndpoint decorates a production runtime, NOT a QA arm API.
    function attach(_runtime,_world,_io,_enabledByRelease)
    {
        if (this.m.RT != null || _enabledByRelease != true || _runtime == null ||
            _world == null || _io == null ||
            !("activationEndpoint" in _io) || !("publishOffer" in _io) || !("takeOffer" in _io) ||
            !("freshOffer" in _io) || !("rememberInvitation" in _io) || !("retireAttempt" in _io)) return false;
        local rt=_io.activationEndpoint(_runtime);
        if (rt == null) return false;
        this.m.RT=rt;
        this.m.World=_world;
        this.m.Transport=_io;
        this.m.Wire=this.new("scripts/coop_shared_bandit_contract_wire");
        this.m.Enabled=true;
        return true;
    },

    function policy()
    {
        local p=this.new("scripts/coop_shared_bandit_contract");
        p.m=clone p.m;
        return p;
    },

    function available()
    {
        local m=this.m;
        return m.Enabled && m.Proposal != null &&
            m.Wire.canUse(m.RT,m.RT.coopNativeLocalPartyId(),m.Proposal,m.Policy);
    },

    function shownOverview(_s,_c)
    {
        if (_s == null || _c == null || !_s.m.IsContract || !_s.isVisible() || _s.isAnimating()) return false;
        local mgr=this.m.World.Contracts;
        return mgr.getActiveContract() == null && mgr.m.IsEventVisible &&
            mgr.m.LastShown == _c && mgr.getOpenContracts().find(_c) != null &&
            _c.m.ActiveScreen != null && _c.m.ActiveScreen.ID == "Overview";
    },

    // Obtain preview from an actual started local Offer, never from a title,
    // a guessed target or a remote ID. Receiver must rederive it separately.
    function objective(_p,_c)
    {
        if (!_p.stockType(_c) || !_c.isValid() || _c.getActiveState().ID != "Offer") return null;
        local h=_p.homeTile(_c), d=_p.destination(_c);
        if (h == null || d == null || !d.isAlive() || !d.isDestructible() || d.getTile()==null ||
            d.getFlags().get("IsEventLocation") ||
            ("OnDestroyed" in d.m && d.m.OnDestroyed != null) ||
            ("OnCombatWithPlayerCallback" in d.m && d.m.OnCombatWithPlayerCallback != null)) return null;
        local model=this.new("scripts/coop_location_encounter_plan"), kind=model.kind(d);
        if ((kind!="R" && kind!="C") || model.scene(d,kind)==null) return null;
        return {Type=_c.getType(),Kind=kind,HX=h.Coords.X,HY=h.Coords.Y,
            TX=d.getTile().Coords.X,TY=d.getTile().Coords.Y};
    },

    function createAttempt(_p,_proposal,_c)
    {
        local m=this.m, role=m.RT.coopNativeLocalPartyId();
        if (!_p.configure(_proposal.Seed,_proposal.Offer,role,_proposal.Objective)) return false;
        local a=this.new("scripts/coop_shared_bandit_acceptance"),
              b=this.new("scripts/coop_shared_bandit_event_overlay"),
              provider=this.new("scripts/coop_shared_bandit_application_provider");
        a.m=clone a.m; b.m=clone b.m; provider.m=clone provider.m;
        if (!provider.open(m.RT,_proposal,_p,a)) return false;
        m.Proposal=_proposal; m.Policy=_p; m.Contract=_c;
        m.Adapter=a; m.Overlay=b; m.Provider=provider;
        m.Stage="CHOOSE";
        return true;
    },

    // Public entry from the real "Invite partner" UI control only. Sending
    // an invitation is not local activation or consent to complete the job.
    function inviteFromUI(_screen,_c)
    {
        local m=this.m;
        if (!m.Enabled || m.Stage!="IDLE" || m.RT.coopNativeLocalPartyId()!="party_A" ||
            !this.shownOverview(_screen,_c)) return false;
        local p=this.policy(), o=this.objective(p,_c), stamp=m.Transport.freshOffer();
        if (o==null || stamp==null) return false;
        local proposal=m.Wire.make(m.RT.coopNativeSessionSeed(),stamp.Offer,stamp.Revision,stamp.Nonce,o,p);
        if (proposal==null || !this.createAttempt(p,proposal,_c)) return false;
        m.Advert=m.Wire.hostOffer(m.RT,proposal,p);
        m.Stage="ADVERTISING";
        return true;
    },

    // The guest navigates normally, then explicitly chooses to consider the
    // displayed local offer for the invitation. No remote auto-clicking.
    function selectGuestOfferFromUI(_screen,_c)
    {
        local m=this.m;
        if (!this.available() || m.RT.coopNativeLocalPartyId()!="party_B" ||
            m.Stage!="CHOOSE" || m.Contract!=null || !this.shownOverview(_screen,_c) ||
            m.Policy.objectiveKey(this.objective(m.Policy,_c)) != m.Proposal.Key) return false;
        m.Contract=_c;
        return true;
    },

    function render(_screen,_stockData,_event,_label)
    {
        local m=this.m;
        if (m.Visible != null) m.Overlay.invalidate(m.Visible);
        m.Visible=null;
        if (m.Stage!="CHOOSE" || _event!=m.Contract || !_screen.m.IsContract || !this.available() ||
            m.Policy.objectiveKey(this.objective(m.Policy,_event))!=m.Proposal.Key) return _stockData;
        local self=this;
        local offer={World=m.World,Runtime=m.RT,Contract=m.Contract,Policy=m.Policy,Adapter=m.Adapter,
            Frontier=function(){return self.available() && self.m.Stage!="CLOSED";}};
        local result=m.Overlay.decorate(_screen,_stockData,_event,offer,_label);
        if (m.Overlay.m.Binding!=null) m.Visible=_screen;
        return result;
    },

    function buttonFromUI(_screen,_id,_stockScreenInput,_stockManagerInput)
    {
        local m=this.m;
        if (typeof _id!="integer" || _id<16384 || _id>=32767)
        {
            // Local stock acceptance/decline remains native and closes only
            // this invitation if it is the proposed contract's Overview.
            if (m.Stage=="CHOOSE" && m.Contract!=null && this.shownOverview(_screen,m.Contract))
                this.close();
            return _stockScreenInput.call(_screen,_id);
        }
        if (m.Stage!="CHOOSE" || m.Visible!=_screen || !this.available()) return null;
        local result=m.Overlay.dispatch(_screen,_id,_stockScreenInput,_stockManagerInput);
        if (m.Adapter.m.LocalChoice!=null) m.Stage="VERIFY";
        else if (m.Adapter.m.Policy!=null) this.close();
        return result;
    },

    function screenHidden(_screen)
    {
        local m=this.m;
        if (m.Visible==_screen) {m.Overlay.invalidate(_screen); m.Visible=null;}
    },

    function close()
    {
        local m=this.m;
        if (m.Provider==null || m.Stage=="CLOSED" || m.Stage=="ADMITTED") return;
        if (m.Visible!=null) this.screenHidden(m.Visible);
        m.Provider.abort();
        m.Stage="CLOSED";
    },

    function tick()
    {
        local m=this.m;
        if (!m.Enabled) return "DISABLED";
        if (m.Stage=="ADMITTED") return m.Stage;
        if (m.Stage=="IDLE" && m.RT.coopNativeLocalPartyId()=="party_B")
        {
            local doc=m.Transport.takeOffer(); // only authenticated host ingress
            if (typeof doc=="string")
            {
                local p=this.policy(), offer=m.Wire.readHostOffer(m.RT,doc,p);
                if (offer!=null && m.Transport.rememberInvitation(offer)==true) this.createAttempt(p,offer,null);
            }
        }
        if (m.Stage=="ADVERTISING" && this.available())
        {
            if (m.World.Contracts.getActiveContract()!=null ||
                m.Policy.objectiveKey(this.objective(m.Policy,m.Contract))!=m.Proposal.Key) this.close();
            else if (m.Transport.publishOffer(m.Advert)==true) m.Stage="CHOOSE";
        }
        if (m.Provider!=null)
        {
            if (m.Stage=="CHOOSE" && m.World.Contracts.getActiveContract()!=null) this.close();
            local status=m.Provider.tick();
            if (status=="CLOSED") this.close();
            if (m.Stage=="VERIFY" || m.Stage=="READY")
                m.Stage=status=="ADMIT_READY"?"READY":"VERIFY";
        }
        return m.Stage;
    },

    // Call once the location coordinator has atomically consumed the gate.
    // The existing policy object remains alive for confirmed settlement.
    function admitted()
    {
        if (this.m.Stage!="READY") return null;
        this.m.Stage="ADMITTED";
        if (this.m.Visible!=null) this.screenHidden(this.m.Visible);
        return this.m.Policy;
    },

    // Caller owns session-scoped replay memory and reliable queue retirement.
    // Do not reopen if the terminal ABORT is still waiting for a send slot.
    function reset()
    {
        local m=this.m;
        if ((m.Stage!="CLOSED" && m.Stage!="ADMITTED") || m.Provider.m.AbortPending ||
            m.Transport.retireAttempt(m.Proposal)!=true) return false;
        m.Policy=null; m.Proposal=null; m.Contract=null; m.Adapter=null;
        m.Overlay=null; m.Provider=null; m.Advert=null; m.Visible=null; m.Stage="IDLE";
        return true;
    },

    function mayAdmit(_canonicalObjective)
    {
        local m=this.m;
        return m.Stage=="READY" && m.Policy.objectiveKey(_canonicalObjective)==m.Proposal.Key &&
            m.Provider.mayAdmit();
    }
};

