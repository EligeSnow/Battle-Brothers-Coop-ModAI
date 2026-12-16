// Scope a world encounter to a currently visible native hostile party.
// The host resolves the party and both locations before calling this policy.
this.coop_world_combat_admission <- {
    function assigned( _view, _role )
    {
        return _role == "party_A" ? _view.A : _view.B;
    },

    function check( _q )
    {
        if (_q == null || _q.Encounters == null || _q.AttackerTile == null ||
            (_q.Role != "party_A" && _q.Role != "party_B")) return { Why="session" };
        local a=this.assigned(_q.Encounters,_q.Role);
        local allyRole=_q.Role == "party_A" ? "party_B" : "party_A";
        local b=this.assigned(_q.Encounters,allyRole);
        if (a.Id != "0") return { Why="busy" };

        local e=_q.Opponent;
        if (e == null || !e.isAlive() || !e.isParty() || e.isLocation() ||
            e.isAlliedWithPlayer() || e.isHiddenToPlayer() ||
            e.getID() <= 0 || e.getID().tostring() != _q.ExpectedOpponent)
            return { Why="opponent" };
        local tile=e.getTile();
        if (tile == null) return { Why="opponent-tile" };
        local coords=tile.Coords;
        if (coords.X != _q.ExpectedX || coords.Y != _q.ExpectedY) return { Why="opponent-moved" };
        local distance=_q.AttackerTile.getDistanceTo(tile);
        if (distance < 0 || distance > 2) return { Why="too-far" };
        if (_q.JoinEncounter != null)
        {
            if (b.Id != _q.JoinEncounter || b.Opponent != _q.ExpectedOpponent) return { Why="different-battle" };
            if (!_q.AlliedConsent || !_q.EntryAllowed) return { Why="entry-not-granted" };
            // Tactical edge choice must then be checked against the actual
            // resolved battlefield and the approach, never chosen by the client.
            return { Why="reinforcement", Id=b.Id, Opponent=b.Opponent };
        }
        if (b.Id != "0" && b.Opponent == _q.ExpectedOpponent) return { Why="opponent-reserved" };
        local together=b.Id == "0" && _q.AlliedConsent && _q.AllyTile != null &&
            _q.AllyTile.getDistanceTo(tile) <= 2 && _q.AllyTile.getDistanceTo(_q.AttackerTile) <= 2;
        return { Why="initial", Opponent=_q.ExpectedOpponent, Together=together,
            X=coords.X, Y=coords.Y, Terrain=tile.TacticalType };
    }
};
