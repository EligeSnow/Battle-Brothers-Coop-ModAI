// An edge withdrawal is an owned tactical action, not a request to leave
// the entire battle. The native operation removes one surviving fighter.
this.coop_scoped_retreat_order <- {
    m={ Pending=null },

    function plan( _q, _tactical, _ctx )
    {
        if (_q == null || _q.Actor == null || _ctx == null || !("AllowRetreat" in _ctx) || !_ctx.AllowRetreat ||
            ("Arena" in _ctx && _ctx.Arena) || ("FleeProhibited" in _ctx && _ctx.FleeProhibited) ||
            _q.Nonce < 1 || _q.Epoch.len() > 6 || _tactical.Entities.isCombatFinished()) return null;
        local size=_tactical.getMapSize(), actor=_q.Actor;
        local check={ Gate=_q.Gate, Battle=_q.Battle, Epoch=_q.Epoch, Sender=_q.Owner, Slot=_q.Slot,
            Actor=actor, Active=_q.Active, RosterRows=_q.Rows, Size=size, Arena=false,
            FleeProhibited=false, MovePending=_tactical.getNavigator().isTravelling(actor) };
        local gate=this.new("scripts/coop_retreat_admission"), a=gate.check(check);
        if (a.Why != "admitted") return null;
        local other=false;
        foreach (row in _q.Rows)
            if (row.Actor != null && row.Actor.getID() != actor.getID() &&
                row.Actor.isAlive() && row.Actor.isPlacedOnMap()) {other=true;break;}
        if (!other) return null;
        local at=actor.getTile().SquareCoords, edge=gate.border(size,at);
        return { Query=check, Receipt=a.Receipt, X=at.X, Y=at.Y, Edge=edge,
            Wire="SR1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
                ";nonce="+_q.Nonce+";at="+at.X+","+at.Y+";edge="+edge };
    },

    function begin( _q, _wire, _tactical, _ctx )
    {
        if (this.m.Pending != null) return false;
        local p=this.plan(_q,_tactical,_ctx);
        if (p == null || p.Wire != _wire) return false;
        local exit=this.new("scripts/coop_retreat_exit");
        if (exit.applyVerified(p.Query,p.Receipt,_tactical) != "exited") return false;
        this.m.Pending={ Q=_q, Plan=p };
        return true;
    },

    function next( _tactical, _ctx )
    {
        local p=this.m.Pending;
        if (p == null || p.Q.Gate.m.AdvancePermitEpoch != null) return null;
        local ghost=p.Q.Actor, bar=_tactical.TurnSequenceBar, active=bar.getActiveEntity();
        if (active == null || active.getID() == ghost.getID()) return null;
        if (ghost.isPlacedOnMap() || !ghost.isAlive() || _tactical.Entities.isCombatFinished())
            throw "scoped-retreat-native-state";
        local owner=null, slot=null;
        foreach (r in _ctx.Rows)
            if (r.Actor != null && r.Actor.getID() == active.getID())
            {
                if (owner != null) throw "scoped-retreat-ambiguous-next";
                owner=r.Company; slot=r.Slot;
            }
        if (owner == null)
            foreach (r in _ctx.Enemies)
                if (r.Actor != null && r.Actor.getID() == active.getID())
                {
                    if (owner != null || active.isPlayerControlled()) throw "scoped-retreat-ambiguous-enemy";
                    owner="enemy"; slot=r.Slot;
                }
        local epoch=(p.Q.Epoch.tointeger()+1).tostring();
        if (owner == null || !p.Q.Gate.recordHostTurn(active,epoch)) throw "scoped-retreat-next-turn";
        this.m.Pending=null;
        return { Out=p.Q.Owner+":"+p.Q.Slot, X=p.Plan.X, Y=p.Plan.Y, Edge=p.Plan.Edge,
            Next=owner+":"+slot, Epoch=epoch };
    }
};
