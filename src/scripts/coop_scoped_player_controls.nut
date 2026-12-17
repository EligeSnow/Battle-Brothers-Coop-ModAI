// Shared scoped-battle input adapter. It does not publish, receive or trust
// packets itself: only the active host-signed coordinator may call begin().
this.coop_scoped_player_controls <- {
    m={Ctx=null, Step=null, Melee=null, Kit=null, Turn=null, Retreat=null, Choice=null, Busy=null,
       NextNonce=0, LastByOwner=null},

    function configure( _ctx )
    {
        if (this.m.Ctx != null || _ctx == null || _ctx.Gate == null || !_ctx.Gate.validU64(_ctx.Battle) ||
            _ctx.Battle == "0" || _ctx.Gate.m.BattleId != _ctx.Battle ||
            _ctx.Gate.m.LocalCompany != _ctx.Role || _ctx.Rows == null || _ctx.Enemies == null)
            return false;
        this.m.Ctx=_ctx;
        this.m.Step=this.new("scripts/coop_scoped_native_step");
        this.m.Melee=this.new("scripts/coop_scoped_melee_order");
        this.m.Turn=this.new("scripts/coop_scoped_turn_handoff");
        if ("AllowKitActions" in _ctx && _ctx.AllowKitActions) this.m.Kit=this.new("scripts/coop_scoped_kit_order");
        if ("AllowRetreat" in _ctx && _ctx.AllowRetreat) this.m.Retreat=this.new("scripts/coop_scoped_retreat_order");
        this.m.LastByOwner={};
        return true;
    },

    function ownRow( _actor )
    {
        if (_actor == null) return null;
        local found=null;
        foreach (row in this.m.Ctx.Rows)
            if (row.Actor != null && row.Actor.getID() == _actor.getID())
            {
                if (found != null) return null;
                found=row;
            }
        return found;
    },

    function targetRow( _tile )
    {
        if (_tile == null || _tile.IsEmpty) return null;
        local a=_tile.getEntity(), found=null;
        if (a == null) return null;
        foreach (row in this.m.Ctx.Enemies)
            if (row.Actor != null && row.Actor.getID() == a.getID())
            {
                if (found != null) return null;
                found=row;
            }
        return found;
    },

    function query( _actor, _active, _nonce, _targetTile, _skill )
    {
        local ctx=this.m.Ctx, row=this.ownRow(_actor), enemy=this.targetRow(_targetTile);
        if (row == null) return null;
        return { Gate=ctx.Gate, Battle=ctx.Battle, Epoch=ctx.Gate.m.LastEpoch, Owner=row.Company,
            Slot=row.Slot, Rows=ctx.Rows, Actor=_actor, Active=_active, Nonce=_nonce, Target=_targetTile,
            TargetTile=_targetTile, Skill=_skill, Enemies=ctx.Enemies,
            TargetSlot=enemy == null ? 0 : enemy.Slot,
            AllowSplitMan="AllowSplitMan" in ctx && ctx.AllowSplitMan && row.Company == "party_A" };
    },

    function proposal( _kind, _q, _tactical, _const )
    {
        if (_q == null) return null;
        if (_kind == "move")
        {
            local p=this.m.Step.plan(_q,_tactical,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "melee" && (_q.Skill != "actives.shoot_bolt" ||
             ("AllowBoundedCrossbow" in this.m.Ctx && this.m.Ctx.AllowBoundedCrossbow)))
        {
            local p=this.m.Melee.plan(_q,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "stance")
        {
            local p=this.m.Melee.planStance(_q);
            return p == null ? null : p.Wire;
        }
        if ((_kind == "swap" || _kind == "reload") && this.m.Kit != null)
        {
            local p=this.m.Kit.plan(_kind,_q,_const);
            return p == null ? null : p.Wire;
        }
        if (_kind == "turn" || _kind == "wait") return this.m.Turn.prepare(_q,_tactical.TurnSequenceBar,_kind == "wait");
        if (_kind == "retreat" && this.m.Retreat != null)
        {
            local p=this.m.Retreat.plan(_q,_tactical,this.m.Ctx);
            return p == null ? null : p.Wire;
        }
        return null;
    },

    function choose( _kind, _actor, _tile, _skill, _tactical, _const )
    {
        if (this.m.Ctx == null || this.m.Busy != null || this.m.Choice != null ||
            this.m.NextNonce >= 2147483647) return false;
        local active=_tactical.TurnSequenceBar.getActiveEntity();
        local q=this.query(_actor,active,this.m.NextNonce+1,_tile,_skill);
        if (q == null || q.Owner != this.m.Ctx.Role) return false;
        local wire=this.proposal(_kind,q,_tactical,_const);
        if (wire == null) return false;
        this.m.NextNonce=q.Nonce;
        this.m.Choice={ Kind=_kind, Query=q, Wire=wire };
        return true;
    },

    function pending() { return this.m.Choice; },

    // Track local UI acceptance separately from committing authenticated action.
    function verify( _wire, _tactical, _const )
    {
        if (this.m.Ctx == null || typeof _wire != "string" || _wire.len() > 260 ||
            this.m.Busy != null || _tactical.Entities.isCombatFinished()) return null;
        local codec=this.new("scripts/coop_encounter_snapshot"), f=codec.pieces(_wire,59);
        local kind=null, nonceAt=null, targetAt=null, skill=null;
        if ((f.len() == 10 || f.len() == 11) && f[0] == "SM1"){kind="move"; nonceAt=4; targetAt=6;}
        else if ((f.len() >= 11 && f.len() <= 13) && f[0] == "SA1" && f[6].find("skill=") == 0)
        {
            kind="melee"; nonceAt=5; targetAt=8; skill=f[6].slice(6);
        }
        else if (f.len() == 8 && f[0] == "SU1" && f[5].find("skill=") == 0)
        {
            kind="stance"; nonceAt=4; skill=f[5].slice(6);
        }
        else if ((f.len() == 11 || f.len() == 13) && f[0] == "SK1")
        {
            nonceAt=4;
            if (f[5] == "kind=reload" && f[6] == "bag=-" && f.len() == 11) kind="reload";
            if (f[5] == "kind=swap" && f.len() == 13 && f[6].find("bag=") == 0 &&
                codec.boundedDecimal(f[6].slice(4),"15"))
            {
                kind="swap";
                skill=f[6].slice(4).tointeger();
            }
        }
        else if (f.len() == 6 && f[0] == "ST1")
        {
            if (f[5] == "kind=end-turn") kind="turn";
            else if (f[5] == "kind=wait-turn") kind="wait";
            nonceAt=4;
        }
        else if (f.len() == 7 && f[0] == "SR1"){kind="retreat"; nonceAt=4;}
        if (kind == null || f[nonceAt].find("nonce=") != 0 ||
            !codec.boundedDecimal(f[nonceAt].slice(6),"2147483647")) return null;
        local nonce=f[nonceAt].slice(6).tointeger(), tile=null;
        if (targetAt != null)
        {
            if (f[targetAt].find("to=") != 0) return null;
            local xy=codec.pieces(f[targetAt].slice(3),44);
            if (xy.len() != 2 || !codec.boundedDecimal(xy[0],"255") || !codec.boundedDecimal(xy[1],"255")) return null;
            local x=xy[0].tointeger(), y=xy[1].tointeger(), size=_tactical.getMapSize();
            if (size == null || x >= size.X || y >= size.Y) return null;
            tile=_tactical.getTileSquare(x,y);
        }
        local active=_tactical.TurnSequenceBar.getActiveEntity();
        if (kind == "stance" && active != null) tile=active.getTile();
        local q=this.query(active,active,nonce,tile,skill);
        if (q == null || (q.Owner in this.m.LastByOwner && this.m.LastByOwner[q.Owner] >= nonce) ||
            this.proposal(kind,q,_tactical,_const) != _wire) return null;
        if (q.Owner == this.m.Ctx.Role && (this.m.Choice == null || this.m.Choice.Wire != _wire)) return null;
        return { Kind=kind, Query=q, Wire=_wire };
    },

    function begin( _wire, _tactical, _const, _time, _fixtureSeed=null )
    {
        local order=this.verify(_wire,_tactical,_const);
        if (order == null) return false;
        local q=order.Query, ok=false;
        if (order.Kind == "move") ok=this.m.Step.begin(q,_wire,_tactical,_const,_time,_fixtureSeed);
        if (order.Kind == "turn" || order.Kind == "wait")
        {
            if (order.Kind == "wait" && _fixtureSeed != null) _fixtureSeed(_wire);
            ok=this.m.Turn.commit(q,_wire,_tactical.TurnSequenceBar,order.Kind == "wait");
        }
        if (order.Kind == "retreat") ok=this.m.Retreat.begin(q,_wire,_tactical,this.m.Ctx);
        if (order.Kind == "swap" || order.Kind == "reload")
        {
            order.KitResult <- this.m.Kit.apply(order.Kind,q,_const,_wire);
            ok=order.KitResult != null;
        }
        if (order.Kind == "stance")
        {
            order.Before <- this.m.Melee.applyStance(q,_wire,_fixtureSeed);
            ok=order.Before != null;
        }
        if (order.Kind == "melee")
        {
            order.Before <- this.m.Melee.apply(q,_wire,_const,_fixtureSeed);
            ok=order.Before != null;
        }
        if (!ok) return false;
        if (!(q.Owner in this.m.LastByOwner)) this.m.LastByOwner[q.Owner] <- q.Nonce;
        else this.m.LastByOwner[q.Owner]=q.Nonce;
        if (q.Owner == this.m.Ctx.Role) this.m.Choice=null;
        this.m.Busy={Order=order,At=_time.getRealTimeF()};
        return true;
    },

    function tick( _tactical, _const, _time )
    {
        local busy=this.m.Busy;
        if (busy == null) return null;
        if (_time.getRealTimeF()-busy.At > 10.0) throw "scoped-control-timeout kind="+busy.Order.Kind;
        local order=busy.Order, after=null;
        if (order.Kind == "swap" || order.Kind == "reload") after=order.KitResult;
        if (order.Kind == "move") after=this.m.Step.tick(_tactical,_time,_const);
        if (order.Kind == "turn" || order.Kind == "wait") after=this.m.Turn.next(_tactical.TurnSequenceBar,this.m.Ctx.Enemies,_const);
        if (order.Kind == "retreat") after=this.m.Retreat.next(_tactical,this.m.Ctx);
        if (order.Kind == "stance")
        {
            local p=order.Before;
            if (p.Actor.getActionPoints() < p.AP && p.Actor.getSkills().hasSkill(p.Effect))
                after={AP=p.Actor.getActionPoints(),Fat=p.Actor.getFatigue(),Effect=p.Effect};
        }
        if (order.Kind == "melee")
        {
            local previous=order.Before;
            local hp=previous.Target.getHitpoints();
            local head=previous.Target.getArmor(_const.BodyPart.Head), body=previous.Target.getArmor(_const.BodyPart.Body);
            local ranged=previous.Weapon != null;
            // A legal shot may miss. Wait for stock virtual events and the
            // unloaded weapon, not for target damage that might never occur.
            if (ranged && (previous.Weapon.isLoaded() ||
                _time.hasEventScheduled(this.TimeUnit.Virtual) ||
                _time.getRealTimeF()-busy.At < 1.5)) return null;
            local secondary="Secondary" in previous && previous.Secondary;
            if (secondary && (_tactical.getNavigator().IsTravelling ||
                _time.hasEventScheduled(this.TimeUnit.Virtual) ||
                _time.getRealTimeF()-busy.At < 0.65)) return null;
            if (previous.Actor.getActionPoints() < previous.AP && _time.getRealTimeF()-busy.At >= 0.35)
            {
                after={ AP=previous.Actor.getActionPoints(), Fat=previous.Actor.getFatigue(),
                    HP=hp, Head=head, Body=body };
                if (secondary)
                {
                    local state=this.m.Melee.secondaryState(previous.Target);
                    if (state == null) return null;
                    after.TargetState <- state;
                }
                if (ranged)
                {
                    after.Ammo <- previous.Ammo.getAmmo().tointeger();
                    after.Loaded <- previous.Weapon.isLoaded();
                }
            }
        }
        if (after == null) return null;
        this.m.Busy=null;
        return { Kind=order.Kind, Order=order, After=after };
    }
};
