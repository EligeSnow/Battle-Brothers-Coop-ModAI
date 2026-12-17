// Source-only shared-contract policy. The world adapter must obtain BOTH
// choices from players, authenticate the peer transport, and keep personal
// contracts on the native path. This module does not publish/consume a lane.
// Current stock adapter: ordinary (non-Baron) Drive Off Brigands only.
this.coop_shared_bandit_contract <- {
    m={Seed=null, Role=null, Offer=null, Objective=null, Key=null,
       LocalAccepted=false, PeerAccepted=false, Declined=false,
       Manager=null, Assets=null, Flags=null, Contract=null, ContractId=0,
       Location=null, Encounter=null, Opponent=null, InCallback=false, StockUpdateTried=false},

    function id(_v,_max)
    {
        return typeof _v == "string" && _v != "0" &&
            this.new("scripts/coop_encounter_snapshot").boundedDecimal(_v,_max);
    },

    function coordinate(_v)
    {
        return typeof _v == "integer" && _v >= -999999 && _v <= 999999;
    },

    function objectiveKey(_o)
    {
        if (typeof _o != "table" ||
            !("Type" in _o) || !("Kind" in _o) || !("HX" in _o) || !("HY" in _o) ||
            !("TX" in _o) || !("TY" in _o) || _o.Type != "contract.drive_away_bandits" ||
            (_o.Kind != "R" && _o.Kind != "C" && _o.Kind != "H") ||
            !this.coordinate(_o.HX) || !this.coordinate(_o.HY) ||
            !this.coordinate(_o.TX) || !this.coordinate(_o.TY) ||
            (_o.HX == _o.TX && _o.HY == _o.TY)) return null;
        return _o.Type+","+_o.HX+","+_o.HY+","+_o.Kind+","+_o.TX+","+_o.TY;
    },

    function configure(_seed,_offer,_role,_objective)
    {
        local key=this.objectiveKey(_objective);
        if (this.m.Seed != null || !this.id(_seed,"18446744073709551615") ||
            !this.id(_offer,"2147483647") || (_role != "party_A" && _role != "party_B") || key == null)
            return false;
        this.m.Seed=_seed;
        this.m.Offer=_offer;
        this.m.Role=_role;
        this.m.Objective=clone _objective;
        this.m.Key=key;
        return true;
    },

    function matchesSession(_root)
    {
        return this.m.Seed != null && _root != null &&
            _root.coopNativeSessionSeed() == this.m.Seed && _root.coopNativeLocalPartyId() == this.m.Role;
    },

    function acceptance(_role)
    {
        if (this.m.Objective == null || (_role != "party_A" && _role != "party_B")) return null;
        return "SCA1;seed="+this.m.Seed+";offer="+this.m.Offer+
            ";role="+_role+";objective="+this.m.Key;
    },

    // Called by the local signed modal, never by target discovery or by an
    // incoming offer. Publishing a choice is an adapter responsibility.
    function acceptLocal(_root,_clickedYes,_objective)
    {
        if (!this.matchesSession(_root) || this.m.Declined || _clickedYes != true ||
            this.objectiveKey(_objective) != this.m.Key) return null;
        this.m.LocalAccepted=true;
        return this.acceptance(this.m.Role);
    },

    // The transport adapter supplies authenticated origin, not an asserted
    // role parsed from the wire. This call alone can never accept for self.
    function observePeerAccept(_root,_authenticatedRole,_wire)
    {
        local peer=this.m.Role == "party_A" ? "party_B" : "party_A";
        if (!this.matchesSession(_root) || this.m.Declined || _authenticatedRole != peer ||
            typeof _wire != "string" || _wire != this.acceptance(peer)) return false;
        this.m.PeerAccepted=true;
        return true;
    },

    function declineBeforeAdmission(_root)
    {
        if (!this.matchesSession(_root) || this.m.Location != null || this.m.Contract != null) return false;
        this.m.Declined=true;
        this.m.LocalAccepted=false;
        this.m.PeerAccepted=false;
        return true;
    },

    function ready() {return this.m.LocalAccepted && this.m.PeerAccepted && !this.m.Declined;}

    function stockType(_c)
    {
        return _c != null && _c.getType() == "contract.drive_away_bandits" &&
            _c.getActiveState() != null && !_c.m.Flags.get("IsRobberBaronPresent") &&
            !_c.m.Flags.get("IsRobberBaronDead");
    },

    function homeTile(_c)
    {
        local h=_c.getHome();
        return h == null || h.isNull() ? null : h.getTile();
    },

    function destination(_c)
    {
        if (!("Destination" in _c.m)) return null;
        local ref=_c.m.Destination;
        return ref == null || ref.isNull() ? null : ref.get();
    },

    function stockObjective(_c)
    {
        if (!this.stockType(_c) || _c.getActiveState().ID != "Running") return null;
        local dest=this.destination(_c), home=this.homeTile(_c);
        if (home == null || dest == null || dest.getTile() == null) return null;
        local kind=this.new("scripts/coop_location_encounter_plan").kind(dest);
        if (kind == null) return null;
        local h=home.Coords, t=dest.getTile().Coords;
        return {Type=_c.getType(),HX=h.X,HY=h.Y,Kind=kind,TX=t.X,TY=t.Y};
    },

    // Capture only the active *local* stock contract and asset manager after
    // matching two explicit choices. Never use a peer's contract ID/payment.
    function bindLocalContract(_root,_world)
    {
        if (!this.matchesSession(_root) || !this.ready() || this.m.Contract != null || _world == null ||
            _world.Contracts == null || _world.Assets == null || _world.Statistics == null) return false;
        local c=_world.Contracts.getActiveContract();
        if (this.objectiveKey(this.stockObjective(c)) != this.m.Key || c.getID() <= 0) return false;
        local flags=_world.Statistics.getFlags();
        if (flags == null) return false;
        this.m.Manager=_world.Contracts;
        this.m.Assets=_world.Assets;
        this.m.Flags=flags;
        this.m.Contract=c;
        this.m.ContractId=c.getID();
        return true;
    },

    // Bind only after the native host admitted both roles. Canonical
    // identity matched across peers; engine IDs below only fence *local*
    // object freshness and bind to the transport-assigned battle.
    function bindBattle(_root,_location)
    {
        if (!this.matchesSession(_root) || !this.ready() || this.m.Location != null || this.m.Contract == null ||
            this.m.Manager.getActiveContract() != this.m.Contract ||
            this.objectiveKey(this.stockObjective(this.m.Contract)) != this.m.Key ||
            _location == null || _location.m.Ticket == null || _location.m.Used) return false;
        local t=_location.m.Ticket, p=t.Plan, o=this.m.Objective;
        if (t.Role != this.m.Role || t.Contract != this.m.ContractId ||
            !this.id(t.Encounter,"18446744073709551615") || p == null || p.Kind != o.Kind ||
            p.X != o.TX || p.Y != o.TY || !this.id(p.Opponent,"2147483647") ||
            p.Site == null || p.Site.isNull() ||
            p.Site.get().getID() != this.destination(this.m.Contract).getID()) return false;
        local view=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != t.Encounter || view.B.Id != t.Encounter ||
            view.A.Opponent != p.Opponent || view.B.Opponent != p.Opponent)
            return false;
        this.m.Location=_location;
        this.m.Encounter=t.Encounter;
        this.m.Opponent=p.Opponent;
        return true;
    },

    function receiptKey()
    {
        if (this.m.Location == null || this.m.Encounter == null) return null;
        local o=this.m.Objective;
        // The signed session offer plus canonical tiles and local role is
        // stable across separate local IDs. No payout value is peer input.
        return "BBCoopSharedBrigands1_"+this.m.Seed+"_"+this.m.Offer+"_"+this.m.Role+
            "_"+o.HX+"_"+o.HY+"_"+o.Kind+"_"+o.TX+"_"+o.TY;
    },

    function victoryMatches(_root,_flow)
    {
        if (!this.matchesSession(_root) || this.m.Location == null || !this.m.Location.m.Used ||
            _flow == null || !_flow.m.Closed || !_flow.m.Applied || _flow.m.Ctx == null ||
            _flow.m.Ctx.Role != this.m.Role || _flow.m.Ctx.Encounter != this.m.Encounter ||
            _flow.m.Ctx.Opponent != this.m.Opponent || typeof _flow.m.Result != "string") return false;
        // In the runtime only the native acknowledged victory can set Closed.
        // Confirm that both assignments retired and the selected local site died.
        local t=this.m.Location.m.Ticket, c=this.new("scripts/coop_encounter_snapshot");
        if (t == null || t.Plan == null || t.Role != this.m.Role || t.Encounter != this.m.Encounter ||
            t.Contract != this.m.ContractId || t.Plan.Opponent != this.m.Opponent ||
            t.Plan.X != this.m.Objective.TX || t.Plan.Y != this.m.Objective.TY ||
            t.Plan.Kind != this.m.Objective.Kind || t.Plan.Site == null ||
            (!t.Plan.Site.isNull() && t.Plan.Site.get().isAlive())) return false;
        local f=c.pieces(_flow.m.Result,59), view=c.decode(_root.coopNativeEncounterSnapshot());
        return f.len() == 7 && f[0] == "WV1" && f[1] == "seed="+this.m.Seed &&
            f[2] == "id="+this.m.Encounter && f[3] == "opponent="+this.m.Opponent &&
            f[4].find("epoch=") == 0 && this.id(f[4].slice(6),"18446744073709551615") &&
            f[5].find("digest=") == 0 && c.boundedDecimal(f[5].slice(7),"65520") &&
            f[6].find("nonce=") == 0 && this.id(f[6].slice(6),"2147483647") &&
            view != null && view.A.Id == "0" && view.B.Id == "0";
    },

    function quietWorld(_root,_state)
    {
        if (_root.coopNativeWorldPhase() != "WORLD" || _root.coopNativePeerLink() != "LIVE" ||
            _state == null || !_state.isVisible() || _state.isInLoadingScreen() ||
            _state.getMenuStack().hasBacksteps()) return false;
        local event=_state.getEventScreen();
        return event != null && !event.isVisible() && !event.isAnimating();
    },

    // Optional adapter step for a paused world after its tactical scene
    // closed: dispatch the ordinary local stock contract update once. It
    // owns the real Running -> Return transition and may open its normal
    // survivor/volunteer choice, which settle() must not interrupt.
    function advanceStockReturn(_root,_state,_flow)
    {
        if (!this.matchesSession(_root) || !this.ready() || !this.victoryMatches(_root,_flow))
            return "no-confirmed-victory";
        if (!this.quietWorld(_root,_state)) return "wait-world";
        local c=this.m.Contract, h=this.homeTile(c);
        if (this.m.Manager.getActiveContract() != c || !this.stockType(c) ||
            c.getID() != this.m.ContractId || h == null ||
            h.Coords.X != this.m.Objective.HX || h.Coords.Y != this.m.Objective.HY ||
            this.destination(c) != null) return "owner-changed";
        if (c.getActiveState().ID == "Return") return "returned";
        if (c.getActiveState().ID != "Running" || this.m.StockUpdateTried) return "wait-stock-return";
        this.m.StockUpdateTried=true;
        try { c.update(); }
        catch(_) { return "needs-review"; }
        return c.getActiveState() != null && c.getActiveState().ID == "Return" ? "returned" : "wait-stock-return";
    },

    // Called from visible WorldState after ordinary contract Running.update
    // has observed the location's death and selected Return. This invokes
    // only the native Success1 option. It never credits assets directly.
    // 0 = unpaid, 1 = attempted (fail closed), 2 = paid and confirmed.
    function settle(_root,_state,_flow)
    {
        if (!this.matchesSession(_root)) return "wrong-session";
        local key=this.receiptKey();
        if (key == null || this.m.Flags == null || !this.ready()) return "not-bound";
        local claim=this.m.Flags.getAsInt(key);
        if (claim == 2) return "already-paid";
        if (claim != 0 || this.m.InCallback) return "needs-review";
        if (!this.victoryMatches(_root,_flow)) return "no-confirmed-victory";
        if (!this.quietWorld(_root,_state)) return "wait-world";
        local c=this.m.Contract, manager=this.m.Manager, assets=this.m.Assets;
        if (manager.getActiveContract() != c || !this.stockType(c) || c.getID() != this.m.ContractId)
            return "owner-changed";
        local h=this.homeTile(c);
        if (h == null || h.Coords.X != this.m.Objective.HX || h.Coords.Y != this.m.Objective.HY ||
            c.getActiveState().ID != "Return" || this.destination(c) != null)
            return "wait-stock-return";
        local employer=c.getHome();
        if (employer == null || employer.isNull() || !c.isPlayerAt(employer))
            return "return-to-employer";
        local screen=c.getScreen("Success1");
        if (screen == null || screen.ID != "Success1" || screen.Options.len() != 1 ||
            typeof screen.Options[0].getResult != "function") return "unsupported-success";
        local amount=c.m.Payment.getOnCompletion(), before=assets.getMoney(), done=manager.getContractsDone();
        if ((typeof amount != "integer" && typeof amount != "float") ||
            !(amount > 0 && amount <= 2147483647) || !(before >= 0 && before <= 2147483647-amount) ||
            done < 0 || done >= 2147483647) return "unsupported-payment";
        this.m.Flags.set(key,1);
        if (this.m.Flags.getAsInt(key) != 1) return "needs-review";
        this.m.InCallback=true;
        try
        {
            c.setScreen("Success1");
            c.processInput(0);
        }
        catch(_)
        {
            // A stock option may have mutated assets before throwing. Never
            // retry an unverified stock callback or try to reverse its side effects.
            this.m.InCallback=false;
            return "needs-review";
        }
        this.m.InCallback=false;
        if (manager.getActiveContract() != null || manager.getContractsDone() != done+1 ||
            assets.getMoney() != before+amount) return "needs-review";
        this.m.Flags.set(key,2);
        return this.m.Flags.getAsInt(key) == 2 ? "paid" : "needs-review";
    }
};
