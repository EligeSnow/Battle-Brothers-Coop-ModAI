// Opt-in staging only: personal contracts take the unchanged native path.
// The coordinator supplies a fresh policy+transport; does not hook automatically.
this.coop_shared_bandit_acceptance <- {
    m={Policy=null, Runtime=null, World=null, Frontier=null, Candidate=null, LocalChoice=null, Activated=null},

    function preview(_c)
    {
        local p=this.m.Policy;
        if (!p.stockType(_c) || _c.getActiveState().ID != "Offer") return null;
        local h=p.homeTile(_c), d=p.destination(_c);
        if (h == null || d == null || !d.isAlive() || d.getTile() == null ||
            d.getFlags().get("IsEventLocation")) return null;
        local k=this.new("scripts/coop_location_encounter_plan").kind(d);
        local o={Type=_c.getType(),HX=h.Coords.X,HY=h.Coords.Y,Kind=k,
            TX=d.getTile().Coords.X,TY=d.getTile().Coords.Y};
        return p.objectiveKey(o) == p.m.Key ? o : null;
    },

    // Call only from the actual local player's explicit "Share this contract"
    // action. An incoming network offer by itself has no authority to arm.
    function armLocal(_root,_world,_p,_c,_frontier,_explicitShare)
    {
        if (_explicitShare != true || this.m.Policy != null || _world == null ||
            _p == null || _p.m.Declined || _p.m.LocalAccepted || !_p.matchesSession(_root) ||
            typeof _frontier != "function" || !_frontier() ||
            _world.Contracts.getActiveContract() != null || _world.Contracts.m.LastShown != _c)
            return false;
        this.m.Policy=_p;
        if (this.preview(_c) == null)
        {
            this.m.Policy=null;
            return false;
        }
        this.m.Runtime=_root;
        this.m.World=_world;
        this.m.Candidate=_c;
        this.m.Frontier=_frontier;
        return true;
    },

    // Invoke at the normal manager processInput entry, with a connection-local
    // proof that this is a fresh physical/UI event, not scripted input.
    function beforeStockInput(_manager,_option,_localUi)
    {
        if (_localUi != true || _option != 0 || this.m.Candidate == null ||
            _manager != this.m.World.Contracts || _manager.getActiveContract() != null ||
            _manager.m.LastShown != this.m.Candidate || _manager.m.IsEventVisible != true ||
            !this.m.Policy.matchesSession(this.m.Runtime) || !this.m.Frontier()) return null;
        local c=this.m.Candidate, screen=c.m.ActiveScreen;
        if (screen == null || screen.ID != "Overview" || screen.Options.len() == 0) return null;
        local obj=this.preview(c);
        if (obj == null) return null;
        this.m.Candidate=null; // consume before stock code, even when it throws
        return {Adapter=this,Contract=c,Objective=obj,Manager=_manager};
    },

    // Invoke after successful return from the same unaltered stock callback.
    // No repeated calls, no acceptance for Baron rolls or changed objectives.
    function afterStockInput(_witness)
    {
        if (_witness == null || _witness.Adapter != this || this.m.LocalChoice != null ||
            _witness.Manager != this.m.World.Contracts ||
            _witness.Manager.getActiveContract() != _witness.Contract || !this.m.Frontier()) return null;
        local p=this.m.Policy;
        if (p.objectiveKey(p.stockObjective(_witness.Contract)) != p.m.Key) return null;
        local accepted=p.acceptLocal(this.m.Runtime,true,_witness.Objective);
        if (accepted != null) {this.m.LocalChoice=accepted; this.m.Activated=_witness.Contract;}
        return accepted;
    },

    // Example seam. Coordinator must furnish real UI provenance, and publish
    // adapter output separately; always call original once, preserve return.
    function dispatch(_manager,_option,_localUi,_original)
    {
        local witness=this.beforeStockInput(_manager,_option,_localUi);
        local result=_original.call(_manager,_option);
        this.afterStockInput(witness);
        return result;
    },

    // ACK is not readiness. The coordinator must authenticate the peer's
    // post-accept activation, both scope states, and no existing assignment.
    function bindAfterPeerActivation(_peerActivated)
    {
        return _peerActivated == true && this.m.LocalChoice != null && this.m.Frontier() && this.m.Activated != null &&
            this.m.World.Contracts.getActiveContract() == this.m.Activated &&
            this.m.Policy.bindLocalContract(this.m.Runtime,this.m.World);
    }
};

