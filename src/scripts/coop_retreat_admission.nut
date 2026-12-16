// Pure admission for a future co-op retreat order. This never relocates an
// actor or invokes the native retreat handler (which sets a shared result).
this.coop_retreat_admission <- {
    function border( _size, _at )
    {
        if (_size == null || _at == null ||
            typeof _size.X != "integer" || typeof _size.Y != "integer" ||
            typeof _at.X != "integer" || typeof _at.Y != "integer" ||
            _size.X < 3 || _size.Y < 3 || _at.X < 0 || _at.Y < 0 ||
            _at.X >= _size.X || _at.Y >= _size.Y) return null;
        // Corners use horizontal boundaries first for deterministic agreement.
        if (_at.Y == 0) return "north";
        if (_at.Y == _size.Y-1) return "south";
        if (_at.X == 0) return "west";
        if (_at.X == _size.X-1) return "east";
        return null;
    },

    function check( _q )
    {
        if (_q == null || _q.Gate == null) return { Why = "no-battle", Receipt = null };
        if (_q.Arena || _q.FleeProhibited) return { Why = "flee-prohibited", Receipt = null };
        if (_q.MovePending) return { Why = "movement-pending", Receipt = null };
        local gate = _q.Gate;
        if (!gate.validU64(_q.Battle) || _q.Battle == "0" || gate.m.BattleId != _q.Battle)
            return { Why = "wrong-battle", Receipt = null };
        if (typeof _q.Slot != "integer" || _q.Slot <= 0 || _q.Slot > 64 ||
            !gate.validPlayerActor(_q.Actor) || gate.ownerOf(_q.Actor.getID()) != _q.Sender)
            return { Why = "wrong-owner", Receipt = null };
        local allowed = _q.Sender == gate.m.LocalCompany ?
            gate.canLocalOrder(_q.Active, _q.Actor, _q.Epoch) :
            gate.canRemoteOrder(_q.Active, _q.Actor, _q.Epoch);
        if (!allowed) return { Why = "wrong-turn", Receipt = null };
        if (_q.RosterRows == null) return { Why = "wrong-slot", Receipt = null };
        local matches = 0;
        foreach (row in _q.RosterRows)
            if (row.Company == _q.Sender && row.Slot == _q.Slot && row.Actor != null &&
                row.Actor.getID() == _q.Actor.getID()) ++matches;
        if (matches != 1) return { Why = "wrong-slot", Receipt = null };
        local tile = _q.Actor.getTile();
        if (tile == null) return { Why = "no-tile", Receipt = null };
        local at = tile.SquareCoords;
        local edge = this.border(_q.Size, at);
        if (edge == null) return { Why = "not-on-edge", Receipt = null };
        return { Why = "admitted", Receipt = "RETREAT1;battle=" + _q.Battle +
            ";epoch=" + _q.Epoch + ";company=" + _q.Sender + ";slot=" + _q.Slot +
            ";x=" + at.X + ";y=" + at.Y + ";edge=" + edge };
    }
};
