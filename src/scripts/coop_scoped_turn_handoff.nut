// Apply exactly one native turn advance for a confirmed scoped order.
// No event from a remote player may grant a second advance by replay.
this.coop_scoped_turn_handoff <- {
    m={Pending=null},
    function prepare( _q, _turnbar=null, _wait=false )
    {
        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null || _q.Rows == null ||
            _q.Gate.m.BattleId != _q.Battle || _q.Gate.m.LastEpoch != _q.Epoch ||
            !_q.Gate.validU64(_q.Epoch) || _q.Epoch.len() > 6 || _q.Epoch == "0" ||
            (_q.Owner != "party_A" && _q.Owner != "party_B") ||
            typeof _q.Slot != "integer" || _q.Slot < 1 || _q.Slot > 64 ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1)
            return null;
        local allowed=_q.Owner == _q.Gate.m.LocalCompany
            ? _q.Gate.canLocalOrder(_q.Active,_q.Actor,_q.Epoch)
            : _q.Gate.canRemoteOrder(_q.Active,_q.Actor,_q.Epoch);
        if (!allowed || _q.Gate.ownerOf(_q.Actor.getID()) != _q.Owner) return null;
        local matches=0;
        foreach (row in _q.Rows)
            if (row.Company == _q.Owner && row.Slot == _q.Slot && row.Actor != null &&
                row.Actor.getID() == _q.Actor.getID()) ++matches;
        if (matches != 1) return null;
        if (_wait && (_turnbar == null || !_turnbar.coopCanWaitTurn(_q.Actor))) return null;
        return "ST1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";kind="+(_wait ? "wait-turn" : "end-turn");
    },
    function commit( _q, _receipt, _turnbar, _wait=false, _round=null )
    {
        if (this.m.Pending != null || _receipt == null || _turnbar == null ||
            (_round!=null && (typeof _round!="integer" || _round<1 || _round>=100000)) ||
            this.prepare(_q,_turnbar,_wait) != _receipt ||
            _turnbar.getActiveEntity() == null || _turnbar.getActiveEntity().getID() != _q.Actor.getID() ||
            !_q.Gate.permitAdvance(_q.Actor,_q.Epoch)) return false;
        this.m.Pending={ Previous=_q.Actor.getID(), Epoch=(_q.Epoch.tointeger()+1).tostring(),
            Battle=_q.Battle, Gate=_q.Gate, Rows=_q.Rows, Wait=_wait, Actor=_q.Actor, Round=_round };
        if (_wait) _turnbar.initNextTurnBecauseOfWait();
        else _turnbar.initNextTurn();
        return true;
    },
    function next( _turnbar, _enemies=null, _const=null, _round=null )
    {
        local p=this.m.Pending;
        if (p == null) return null;
        if(p.Round!=null && (typeof _round!="integer" || _round<p.Round || _round>p.Round+1))
            throw "scoped-advance-invalid-round";
        local rolled=p.Round!=null && _round==p.Round+1;
        local actor=_turnbar.getActiveEntity();
        if (p.Gate.m.AdvancePermitEpoch != null)
        {
            // Native initNextTurn can defer while UI animation or a virtual
            // event is still active. Retry without bypassing its checks.
            if (!rolled && actor != null && actor.getID() == p.Previous)
            {
                if (p.Wait) _turnbar.initNextTurnBecauseOfWait();
                else _turnbar.initNextTurn();
            }
            return null;
        }
        // Waiting can make the same unit last in this round and first
        // in the following round. Actor identity alone isn't a turn ID.
        if (actor == null || (actor.getID() == p.Previous && (!rolled || p.Wait))) return null;
        if (p.Wait && !p.Actor.isWaitActionSpent()) throw "scoped-wait-not-recorded";
        local found=null;
        foreach (row in p.Rows)
            if (row.Actor != null && row.Actor.getID() == actor.getID())
            {
                if (found != null) return null;
                found=row;
            }
        if (found == null)
        {
            if (_enemies == null || actor.isPlayerControlled() || p.Gate.ownerOf(actor.getID()) != null) return null;
            foreach (row in _enemies)
                if (row.Actor != null && row.Actor.getID() == actor.getID())
                {
                    if (found != null) return null;
                    found={ Company="enemy", Slot=row.Slot };
                }
        }
        if (found == null || !p.Gate.recordHostTurn(actor,p.Epoch)) return null;
        this.m.Pending=null;
        local result={ Actor=actor, Owner=found.Company, Slot=found.Slot, Epoch=p.Epoch };
        if(rolled) result.Round <- _round;
        if (p.Wait)
            result.WaitState <- p.Actor.getActionPoints()+","+p.Actor.getFatigue()+","+p.Actor.getHitpoints()+","+
                p.Actor.getArmor(_const.BodyPart.Head).tointeger()+","+p.Actor.getArmor(_const.BodyPart.Body).tointeger()+","+
                p.Actor.getMoraleState()+","+(p.Actor.isAlive() ? 1 : 0);
        return result;
    }
};
