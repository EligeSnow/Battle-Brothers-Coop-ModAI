// An exact tactical route for any currently owned actor on any
// scoped battlefield. The coordinator delivers a receipt before begin().
this.coop_scoped_native_step <- {
    m = { Running=null, Nonces=null },

    function plan( _q, _tactical, _const )
    {
        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null ||
            _q.Gate.m.BattleId != _q.Battle || _q.Epoch != _q.Gate.m.LastEpoch ||
            !_q.Gate.validU64(_q.Battle) || !_q.Gate.validU64(_q.Epoch) ||
            _q.Battle == "0" || _q.Epoch == "0" ||
            (_q.Owner != "party_A" && _q.Owner != "party_B") ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1 ||
            typeof _q.Slot != "integer" || _q.Slot < 1 || _q.Slot > 64 ||
            _q.Rows == null || _q.Target == null || _tactical.Entities.isCombatFinished() ||
            !_q.Actor.isAlive() || !_q.Actor.isPlacedOnMap() || _q.Actor.getCurrentProperties().IsRooted)
            return null;
        local gate=_q.Gate, actor=_q.Actor, nav=_tactical.getNavigator();
        if (gate.ownerOf(actor.getID()) != _q.Owner || nav.isTravelling(actor)) return null;
        local allowed=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,actor,_q.Epoch)
            : gate.canRemoteOrder(_q.Active,actor,_q.Epoch);
        if (!allowed) return null;
        local same=0;
        foreach (row in _q.Rows)
            if (row.Company == _q.Owner && row.Slot == _q.Slot && row.Actor != null &&
                row.Actor.getID() == actor.getID()) ++same;
        if (same != 1) return null;

        local from=actor.getTile(), target=_q.Target;
        // A fighter may enter a threatened hex to engage. Leaving one can
        // trigger a free attack; the protocol does not replicate that yet.
        if (!target.IsEmpty || !target.IsDiscovered || target.Type == _const.Tactical.TerrainType.Impassable ||
            from.hasZoneOfControlOtherThan(actor.getAlliedFactions())) return null;
        local distance=from.getDistanceTo(target);
        if (distance < 1 || distance > 12) return null;

        local settings=nav.createSettings();
        settings.ActionPointCosts=actor.getActionPointCosts();
        settings.FatigueCosts=actor.getFatigueCosts();
        settings.FatigueCostFactor=_const.Movement.FatigueCostFactor;
        settings.ActionPointCostPerLevel=actor.getLevelActionPointCost();
        settings.FatigueCostPerLevel=actor.getLevelFatigueCost();
        settings.ZoneOfControlCost=4;
        settings.AlliedFactions=actor.getAlliedFactions();
        settings.Faction=actor.getFaction();
        settings.AllowZoneOfControlPassing=false;
        settings.IsPlayer=true;
        if (!nav.findPath(from,target,settings,0)) return null;
        settings.ZoneOfControlCost=0;
        local ap=actor.getActionPoints(), fat=actor.getFatigue();
        local cost=nav.getCostForPath(actor,settings,ap,actor.getFatigueMax()-fat);
        if (cost.Tiles < 1 || cost.Tiles > 12 || !cost.IsComplete || cost.End == null ||
            cost.End.ID != target.ID || cost.IsMissingActionPoints || cost.IsMissingFatigue ||
            cost.ActionPointsRequired < 1 || cost.ActionPointsRequired > ap)
        {
            nav.clearPath();
            return null;
        }
        local a=from.SquareCoords, b=target.SquareCoords;
        return { Wire="SM1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";from="+a.X+","+a.Y+";to="+b.X+","+b.Y+";ap="+ap+";fat="+fat+";path="+cost.Tiles+","+cost.ActionPointsRequired,
            X=b.X,Y=b.Y,AP=ap,Fat=fat,Tiles=cost.Tiles,Required=cost.ActionPointsRequired };
    },

    function begin( _q, _receipt, _tactical, _const, _time )
    {
        if (typeof _receipt != "string" || _receipt.len() > 250 || this.m.Running != null ||
            _q == null || typeof _q.Nonce != "integer") return false;
        if (this.m.Nonces == null) this.m.Nonces={};
        if (_q.Owner in this.m.Nonces && this.m.Nonces[_q.Owner] >= _q.Nonce) return false;
        local plan=this.plan(_q,_tactical,_const);
        if (plan == null || plan.Wire != _receipt) return false;
        this.m.Nonces[_q.Owner] <- _q.Nonce;
        this.m.Running={ Actor=_q.Actor, Plan=plan, At=_time.getRealTimeF() };
        return true;
    },

    function tick( _tactical, _time )
    {
        local run=this.m.Running;
        if (run == null) return null;
        if (_time.getRealTimeF()-run.At > 10.0 || !run.Actor.isAlive() || !run.Actor.isPlacedOnMap())
            throw "scoped-step-travel";
        local actor=run.Actor, nav=_tactical.getNavigator();
        actor.onUpdate();
        if (nav.travel(actor,actor.getActionPoints(),actor.getFatigueMax()-actor.getFatigue())) return null;
        this.m.Running=null;
        local after=actor.getTile().SquareCoords, p=run.Plan;
        if (after.X != p.X || after.Y != p.Y || actor.getActionPoints() != p.AP-p.Required || actor.getFatigue() <= p.Fat)
            throw "scoped-step-arrival expected="+p.X+","+p.Y+" actual="+after.X+","+after.Y+
                " ap="+p.AP+":"+actor.getActionPoints()+" fat="+p.Fat+":"+actor.getFatigue();
        _tactical.TurnSequenceBar.updateEntity(actor.getID());
        return { X=after.X,Y=after.Y,AP=actor.getActionPoints(),Fat=actor.getFatigue() };
    }
};
