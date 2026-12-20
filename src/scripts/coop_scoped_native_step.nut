// An exact tactical route for any currently owned actor on any
// scoped battlefield. The coordinator delivers a receipt before begin().
this.coop_scoped_native_step <- {
    m = { Running=null, Nonces=null },

    function reaction( _q, _from, _to )
    {
        local a=_q.Actor;
        if (!_from.hasZoneOfControlOtherThan(a.getAlliedFactions()) ||
            a.getCurrentProperties().IsImmuneToZoneOfControl ||
            (_from.Properties.Effect!=null && _from.Properties.Effect.Type=="smoke")) return null;
        // Limit the first shared implementation to one checked native melee
        // reaction on a single step out of exactly one known enemy's ZOC.
        if (_from.getDistanceTo(_to) != 1 ||
            _from.getZoneOfControlCountOtherThan(a.getAlliedFactions()) != 1 ||
            !("Enemies" in _q))
            return false;
        local foe=null;
        foreach (row in _q.Enemies)
        {
            local e=row.Actor;
            if (e == null || !e.isAlive() || !e.isPlacedOnMap() || e.getTile().getDistanceTo(_from) != 1 ||
                !e.onMovementInZoneOfControl(a,false)) continue;
            local skill=e.getSkills().getAttackOfOpportunity();
            if (foe!=null || skill==null) return false;
            local id=skill.getID();
            if (typeof id!="string" || id.len()<9 || id.len()>40 || id.find("actives.")!=0) return false;
            foreach(c in id)
                if (c!=46 && c!=95 && (c<97 || c>122) && (c<48 || c>57)) return false;
            if (!("coopHasDepartureWitness" in e) || !e.coopHasDepartureWitness()) return false;
            if (_to.hasZoneOfControlOtherThan(a.getAlliedFactions()) &&
                (_to.getZoneOfControlCountOtherThan(a.getAlliedFactions())!=1 ||
                 e.getTile().getDistanceTo(_to)!=1 || e.onMovementInZoneOfControl(a,true))) return false;
            foe={Actor=e,Slot=row.Slot,Skill=id};
        }
        // Exclude non-registered actors (e.g. summoned units) via the native
        // tile's total ZOC count above, without sending process-local IDs.
        return foe == null ? false : foe;
    },

    function condition( _actor, _const )
    {
        local main=_actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand),
            off=_actor.getItems().getItemAtSlot(_const.ItemSlot.Offhand);
        return (main == null ? -1 : (main.m.Condition*100).tointeger())+","+
            (off == null ? -1 : (off.m.Condition*100).tointeger())+","+
            _actor.getHitpoints().tointeger()+","+
            _actor.getArmor(_const.BodyPart.Head).tointeger()+","+
            _actor.getArmor(_const.BodyPart.Body).tointeger()+","+_actor.getMoraleState();
    },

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
        if (!target.IsEmpty || !target.IsDiscovered || target.Type == _const.Tactical.TerrainType.Impassable ||
            actor.getCurrentProperties().IsStunned) return null;
        local foe=this.reaction(_q,from,target);
        if (foe == false) return null;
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
        settings.AllowZoneOfControlPassing=foe!=null ||
            actor.getCurrentProperties().IsImmuneToZoneOfControl ||
            (from.Properties.Effect!=null && from.Properties.Effect.Type=="smoke");
        settings.IsPlayer=true;
        if (!nav.findPath(from,target,settings,0)) return null;
        settings.ZoneOfControlCost=0;
        local ap=actor.getActionPoints(), fat=actor.getFatigue();
        local cost=nav.getCostForPath(actor,settings,ap,actor.getFatigueMax()-fat);
        if (cost.Tiles < 1 || cost.Tiles > 12 || (foe != null && cost.Tiles != 1) || !cost.IsComplete || cost.End == null ||
            cost.End.ID != target.ID || cost.IsMissingActionPoints || cost.IsMissingFatigue ||
            cost.ActionPointsRequired < 1 || cost.ActionPointsRequired > ap)
        {
            nav.clearPath();
            return null;
        }
        local a=from.SquareCoords, b=target.SquareCoords;
        return { Wire="SM1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";from="+a.X+","+a.Y+";to="+b.X+","+b.Y+";ap="+ap+";fat="+fat+";path="+cost.Tiles+","+cost.ActionPointsRequired+
                (foe == null ? "" : ";reaction="+foe.Slot+","+(foe.Skill=="actives.bash"?"":foe.Skill+",")+this.condition(actor,_const)+","+this.condition(foe.Actor,_const)),
            X=b.X,Y=b.Y,FromX=a.X,FromY=a.Y,AP=ap,Fat=fat,Tiles=cost.Tiles,Required=cost.ActionPointsRequired,Foe=foe };
    },

    function begin( _q, _receipt, _tactical, _const, _time, _seed=null )
    {
        if (typeof _receipt != "string" || _receipt.len() > 250 || this.m.Running != null ||
            _q == null || typeof _q.Nonce != "integer") return false;
        if (this.m.Nonces == null) this.m.Nonces={};
        if (_q.Owner in this.m.Nonces && this.m.Nonces[_q.Owner] >= _q.Nonce) return false;
        local plan=this.plan(_q,_tactical,_const);
        if (plan == null || plan.Wire != _receipt) return false;
        if (plan.Foe != null && _seed == null) return false;
        local run={ Actor=_q.Actor, Plan=plan, At=_time.getRealTimeF(), Reaction=0, Hit=null, Released=false, Hook=null };
        if (plan.Foe != null)
        {
            local foe=plan.Foe.Actor, scope=this.getroottable();
            if ("CoopScopedDepartureWitness" in scope) return false;
            local callback=function(attacker,target,isOnEnter,complete,hit=null)
            {
                if (isOnEnter || attacker == null || target == null ||
                    attacker.getID() != foe.getID() || target.getID() != run.Actor.getID()) return;
                if (!complete && run.Reaction == 0)
                {
                    _seed(_receipt+":reaction");
                    run.Reaction=1;
                }
                                else if (complete && run.Reaction == 1)
                {
                    run.Reaction=2;
                    run.Hit=hit;
                }
                else throw "scoped-step-duplicate-reaction";
            };
            run.Hook={Scope=scope,Callback=callback};
            scope.CoopScopedDepartureWitness <- callback;
        }
        this.m.Nonces[_q.Owner] <- _q.Nonce;
        this.m.Running=run;
        return true;
    },

    function stop()
    {
        local run=this.m.Running;
        if (run == null) return;
        local hook=run.Hook;
        if (hook!=null && "CoopScopedDepartureWitness" in hook.Scope &&
            hook.Scope.CoopScopedDepartureWitness==hook.Callback)
            delete hook.Scope.CoopScopedDepartureWitness;
        this.m.Running=null;
    },

    function tick( _tactical, _time, _const=null )
    {
        local run=this.m.Running;
        if (run == null) return null;
        if (_time.getRealTimeF()-run.At > 10.0 || !run.Actor.isAlive() || !run.Actor.isPlacedOnMap())
        {
            this.stop();
            throw "scoped-step-travel";
        }
        local actor=run.Actor, nav=_tactical.getNavigator(), p=run.Plan;
        actor.onUpdate();
        if (!run.Released) run.Released=!nav.travel(actor,actor.getActionPoints(),actor.getFatigueMax()-actor.getFatigue());
        if (!run.Released) return null;
        if (p.Foe != null && (actor.isPlayingRenderAnimation() || _time.hasEventScheduled(this.TimeUnit.Virtual))) return null;
        this.stop();
        local after=actor.getTile().SquareCoords;
        if (p.Foe != null)
        {
            local reached=after.X == p.X && after.Y == p.Y;
            if (run.Reaction != 2 || actor.getMoraleState() == _const.MoraleState.Fleeing ||
                !(reached || (after.X == p.FromX && after.Y == p.FromY)) ||
                (reached && actor.getActionPoints() != p.AP-p.Required))
                throw "scoped-step-unconfirmed-reaction called="+run.Reaction+" tile="+after.X+","+after.Y+
                    " expected="+p.X+","+p.Y+" ap="+p.AP+":"+actor.getActionPoints()+" required="+p.Required+
                    " state="+this.condition(actor,_const)+"/"+this.condition(p.Foe.Actor,_const);
            _tactical.TurnSequenceBar.updateEntity(actor.getID());
            local details=(run.Hit == null ? "-" : run.Hit ? "1" : "0")+","+this.condition(actor,_const)+","+this.condition(p.Foe.Actor,_const);
            this.logInfo("COOP_PREVIEW_DISENGAGE_PASS reached="+reached+" state="+details);
            return { X=after.X,Y=after.Y,AP=actor.getActionPoints(),Fat=actor.getFatigue(),Reaction=details };
        }
        if (after.X != p.X || after.Y != p.Y || actor.getActionPoints() != p.AP-p.Required || actor.getFatigue() <= p.Fat)
            throw "scoped-step-arrival expected="+p.X+","+p.Y+" actual="+after.X+","+after.Y+
                " ap="+p.AP+":"+actor.getActionPoints()+" fat="+p.Fat+":"+actor.getFatigue();
        _tactical.TurnSequenceBar.updateEntity(actor.getID());
        return { X=after.X,Y=after.Y,AP=actor.getActionPoints(),Fat=actor.getFatigue() };
    }
};
