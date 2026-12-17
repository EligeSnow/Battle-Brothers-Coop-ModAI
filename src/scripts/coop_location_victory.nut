// Narrow stock completion for a host-led bandit location. No guest-side
// contract payout, no simulated callbacks for scripted leaders or specials.
this.coop_location_victory <- {
    m={ Ticket=null, Used=false },

    function checkSite(_plan,_role)
    {
        if (_plan == null || _plan.Site == null || _plan.Site.isNull() ||
            (_role != "party_A" && _role != "party_B")) return null;
        local site=_plan.Site.get(), model=this.new("scripts/coop_location_encounter_plan");
        if (model.kind(site) != _plan.Kind || !site.isDestructible() ||
            site.getTile() == null || model.scene(site,_plan.Kind) == null ||
            site.getTile().Coords.X != _plan.X || site.getTile().Coords.Y != _plan.Y ||
            (_role == "party_A" && site.getID().tostring() != _plan.Opponent)) return null;
        return site;
    },

    function matchingContract(_site)
    {
        local c=this.World.Contracts.getActiveContract();
        if (c == null || !("Destination" in c.m) ||
            c.m.Destination == null || c.m.Destination.isNull() ||
            c.m.Destination.get().getID() != _site.getID()) return null;
        return c;
    },

    function prepare(_plan,_role,_encounter,_allowGuestOwner=false)
    {
        if (this.m.Ticket != null ||
            typeof _encounter != "string" ||
            !this.new("scripts/coop_encounter_snapshot").boundedDecimal(_encounter,"18446744073709551615") ||
            _encounter == "0") return false;
        local site=this.checkSite(_plan,_role);
        if (site == null) return false;
        local contract=this.matchingContract(site), contractId=null;
        if ("OnDestroyed" in site.m && site.m.OnDestroyed != null) return false;
        if (contract != null)
        {
            // Another contract may install a scripted combat or replace the
            // garrison. The ordinary bandit contract advances on world update
            // when its actual destination ceases to exist.
            if ((_role == "party_B" && !_allowGuestOwner) || contract.getType() != "contract.drive_away_bandits" ||
                contract.getActiveState() == null || contract.getActiveState().ID != "Running" ||
                contract.m.Flags.get("IsRobberBaronPresent")) return false;
            contractId=contract.getID();
        }
        else if ("OnCombatWithPlayerCallback" in site.m && site.m.OnCombatWithPlayerCallback != null)
            return false;
        this.m.Ticket={Plan=_plan,Role=_role,Encounter=_encounter,Contract=contractId};
        return true;
    },

    function verifiedSiteForReturn(_root,_flow)
    {
        local t=this.m.Ticket;
        if (t == null || this.m.Used || _flow == null || !_flow.m.Closed ||
            _flow.m.Ctx == null || _flow.m.Ctx.Encounter != t.Encounter ||
            _flow.m.Ctx.Opponent != t.Plan.Opponent || _flow.m.Ctx.Role != t.Role ||
            typeof _flow.m.Result != "string") return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(_flow.m.Result,59);
        if (f.len() != 7 || f[0] != "WV1" || f[1] != "seed="+_root.coopNativeSessionSeed() ||
            f[2] != "id="+t.Encounter || f[3] != "opponent="+t.Plan.Opponent) return null;
        local view=c.decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != "0" || view.B.Id != "0") return null;
        local site=this.checkSite(t.Plan,t.Role);
        if (site == null) return null;
        local now=this.matchingContract(site);
        if ((now == null ? null : now.getID()) != t.Contract ||
            (now != null && (now.getActiveState() == null || now.getActiveState().ID != "Running" ||
                now.m.Flags.get("IsRobberBaronPresent")))) return null;
        return site;
    },

    function retire(_root,_flow)
    {
        // Caller preflights before any economic write, then commits only after
        // that local settlement has succeeded. Never call this on an abort.
        if (_flow == null || !_flow.m.Applied) return false;
        local site=this.verifiedSiteForReturn(_root,_flow);
        if (site == null) return false;
        local contract=this.m.Ticket.Contract == null ? null : this.matchingContract(site);
        this.m.Used=true;
        site.clearTroops();
        if (this.m.Ticket.Role == "party_A")
            site.onCombatLost();
        else
        {
            // Mirror world removal without replaying owner's contract,
            // ambitions, achievements or OnDestroyed callbacks.
            if (site.hasLabel("name")) site.getLabel("name").Visible=false;
            site.fadeOutAndDie();
        }
        if (site.isAlive()) return false;
        // Only the player who actually owns this exact stock contract
        // retires its destination. The stock manager advances and pays
        // that local contract; network authority does not confer payment.
        if (contract != null && this.matchingContract(site) == contract)
            contract.m.Destination=null;
        return true;
    }
};
