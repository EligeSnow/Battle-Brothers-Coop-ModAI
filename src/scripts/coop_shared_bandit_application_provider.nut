// Detached c-lane activation proof. A matching proposal is provided by the
// coordinator; receipt alone never opts a player into the stock contract.
this.coop_shared_bandit_application_provider <- {
    m={Root=null, Proposal=null, Policy=null, Adapter=null, Wire=null,
       Role=null, Sent=null, PeerReady=false, Bound=false, BoundSent=null, PeerBound=false, Closed=false, AbortPending=false},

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

    function document(_role,_stage="ready")
    {
        return "CAB1;"+_stage+"=1;role="+_role+this.m.Wire.signature(this.m.Proposal);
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

    function publish(_stage)
    {
        local r=this.m.Root.coopNativePublishApplicationQA("c|"+this.document(this.m.Role,_stage));
        return typeof r == "string" && r.find("QUEUED:") == 0 &&
            this.m.Wire.positive(r.slice(7),"18446744073709551615") ? r.slice(7) : null;
    },

    // Local cancel immediately closes even if the notification cannot yet be
    // queued; subsequent ticks may retry it while the scope is still healthy.
    function abort(_notify=true)
    {
        if (this.m.Closed) return;
        this.m.Closed=true;
        this.m.AbortPending=_notify;
    },

    function available()
    {
        return this.m.Root != null &&
            this.m.Wire.canUse(this.m.Root,this.m.Role,this.m.Proposal,this.m.Policy);
    },

    // Call once more immediately before trying location admission. The
    // existing encounter coordinator still owns the atomic scope transition.
    // Once scoped, it must not evaluate this pre-admission world gate again.
    function mayAdmit()
    {
        return this.tick() == "ADMIT_READY";
    },

    function tick()
    {
        local root=this.m.Root, policy=this.m.Policy;
        if (!this.available())
        {
            this.abort(false);
            return "CLOSED";
        }
        local peer=this.m.Role == "party_A" ? "party_B" : "party_A";
        local drained=false;
        local ready=this.document(peer), bound=this.document(peer,"bound"), cancel=this.document(peer,"abort");
        for (local i=0;i<8;++i)
        {
            local doc=root.coopNativeTakeApplicationQA("c");
            if (doc == "UNAVAILABLE" || doc == null) {drained=true; break;}
            if (doc == cancel)
            {
                this.abort(false);
                this.m.AbortPending=false;
            }
            if (doc == ready) this.m.PeerReady=true;
            // An early/out-of-order BOUND cannot be promoted on a later READY.
            if (this.m.PeerReady && doc == bound) this.m.PeerBound=true;
        }

        local active=this.validLocal();
        if (policy.m.Declined || (!active && this.m.Sent != null) ||
            (this.m.Bound && policy.m.Contract != this.m.Adapter.m.Activated)) this.abort();
        if (this.m.Closed)
        {
            if (this.m.AbortPending && this.publish("abort") != null) this.m.AbortPending=false;
            return "CLOSED";
        }

        if (!drained) return "WAIT_INGRESS"; // do not pass over an already queued cancel
        if (!active) return "WAIT_LOCAL";
        if (this.m.Sent == null)
        {
            this.m.Sent=this.publish("ready");
            if (this.m.Sent == null) return "WAIT_QUEUE";
        }

        if (!this.m.PeerReady) return "WAIT_PEER";
        local ack=root.coopNativeApplicationAckedQA("c");
        if (!this.decimalAtLeast(ack,this.m.Sent)) return "WAIT_DELIVERY";
        if (!this.m.Bound)
        {
            if (!policy.observePeerAccept(root,peer,policy.acceptance(peer)) ||
                !this.m.Adapter.bindAfterPeerActivation(true))
            {
                this.abort();
                return "CLOSED";
            }
            this.m.Bound=true;
        }
        if (this.m.BoundSent == null)
        {
            this.m.BoundSent=this.publish("bound");
            if (this.m.BoundSent == null) return "WAIT_BOUND_QUEUE";
        }
        if (!this.m.PeerBound) return "WAIT_PEER_BOUND";
        if (!this.decimalAtLeast(ack,this.m.BoundSent)) return "WAIT_BOUND_DELIVERY";
        return "ADMIT_READY";
    }
};

