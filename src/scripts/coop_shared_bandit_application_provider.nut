// Detached c-lane activation proof. A matching proposal is provided by the
// coordinator; receipt alone never opts a player into the stock contract.
this.coop_shared_bandit_application_provider <- {
    m={Root=null, Proposal=null, Policy=null, Adapter=null, Wire=null,
       Role=null, Sent=null, PeerReady=false, Bound=false, Closed=false},

    function open(_root,_proposal,_policy,_adapter)
    {
        if (this.m.Root != null || _root == null || _adapter == null) return false;
        foreach(k in ["coopNativeArmApplicationLaneQA","coopNativePublishApplicationQA",
                      "coopNativeTakeApplicationQA","coopNativeApplicationAckedQA"])
            if (!(k in _root)) return false;
        local wire=this.new("scripts/coop_shared_bandit_contract_wire");
        local role=_root.coopNativeLocalPartyId();
        if (!wire.canUse(_root,role,_proposal,_policy) ||
            _root.coopNativeArmApplicationLaneQA("BB-COOP-APPLICATION-LANE-QA-1") != "READY")
            return false;
        this.m.Root=_root;
        this.m.Wire=wire;
        this.m.Proposal=clone _proposal;
        this.m.Proposal.Objective=clone _proposal.Objective;
        this.m.Policy=_policy;
        this.m.Adapter=_adapter;
        this.m.Role=role;
        return true;
    },

    function document(_role)
    {
        return "CAB1;ready=1;role="+_role+this.m.Wire.signature(this.m.Proposal);
    },

    function validLocal()
    {
        local a=this.m.Adapter, p=this.m.Policy;
        if (a.m.Policy != p || a.m.Runtime != this.m.Root || a.m.World == null ||
            !p.m.LocalAccepted || p.m.Declined ||
            a.m.LocalChoice != p.acceptance(this.m.Role) || !a.m.Frontier())
            return false;
        local c=a.m.World.Contracts.getActiveContract();
        return c != null && c == a.m.Activated && p.objectiveKey(p.stockObjective(c)) == this.m.Proposal.Key;
    },

    function decimalAtLeast(_v,_old)
    {
        if (!this.m.Wire.positive(_v,"18446744073709551615")) return false;
        return _v.len() != _old.len() ? _v.len() > _old.len() : _v >= _old;
    },

    function abort()
    {
        this.m.Closed=true;
    },

    // Caller gives this instance exclusive ownership of c until it closes.
    // The native authenticated peer transport is the origin; payloads are
    // exact session/offer/rev/nonce/objective/role comparisons, not authority.
    function tick()
    {
        local root=this.m.Root, policy=this.m.Policy, wire=this.m.Wire;
        if (root == null || this.m.Closed) return "CLOSED";
        if (!wire.canUse(root,this.m.Role,this.m.Proposal,policy) || policy.m.Declined)
        {
            this.abort();
            return "CLOSED";
        }
        if (this.m.Bound) return "BOUND";
        local active=this.validLocal();
        if (!active && this.m.Sent != null)
        {
            this.abort(); // prepared local contract is no longer the same
            return "CLOSED";
        }

        local peer=this.m.Role == "party_A" ? "party_B" : "party_A";
        local doc=root.coopNativeTakeApplicationQA("c");
        if (doc == this.document(peer)) this.m.PeerReady=true;
        if (!active) return "WAIT_LOCAL";
        if (this.m.Sent == null)
        {
            local r=root.coopNativePublishApplicationQA("c|"+this.document(this.m.Role));
            if (typeof r != "string" || r.find("QUEUED:") != 0 ||
                !wire.positive(r.slice(7),"18446744073709551615")) return "WAIT_QUEUE";
            this.m.Sent=r.slice(7);
        }

        if (!this.m.PeerReady) return "WAIT_PEER";
        if (!this.decimalAtLeast(root.coopNativeApplicationAckedQA("c"),this.m.Sent))
            return "WAIT_DELIVERY";
        if (!policy.observePeerAccept(root,peer,policy.acceptance(peer)) ||
            !this.m.Adapter.bindAfterPeerActivation(true))
        {
            this.abort();
            return "CLOSED";
        }
        this.m.Bound=true;
        return "BOUND";
    }
};

