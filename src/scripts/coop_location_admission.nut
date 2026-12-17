// Admission policy for a host-led bandit location. The game adapter must
// have obtained separate local consent before it calls either mutating API.
// Never treat receiving a plan or transport ACK as a player's consent.
this.coop_location_admission <- {
    function near(_world,_plan,_tile)
    {
        if (_plan == null || _tile == null || !_world.isValidTile(_plan.X,_plan.Y)) return false;
        local destination=_world.getTile(_plan.X,_plan.Y);
        return destination != null && _tile.getDistanceTo(destination) <= 2;
    },

    function available(_view)
    {
        return _view != null && _view.A.Id == "0" && _view.B.Id == "0";
    },

    function guestIntent(_plan,_seed,_view,_nonce,_consent,_playerTile,_world)
    {
        local c=this.new("scripts/coop_encounter_snapshot");
        if (!_consent || !this.available(_view) || !this.near(_world,_plan,_playerTile) ||
            typeof _seed != "string" || !c.boundedDecimal(_seed,"18446744073709551615") ||
            _seed == "0" || typeof _nonce != "string" || !c.boundedDecimal(_nonce,"2147483647") || _nonce == "0")
            return null;
        return "WQ1;seed="+_seed+";rev="+_view.Revision+";opponent="+_plan.Opponent+
            ";x="+_plan.X+";y="+_plan.Y+";join=0;nonce="+_nonce;
    },

    function hostApprove(_plan,_wire,_seed,_view,_worldDoc,_consent,_playerTile,_world)
    {
        if (!_consent || !this.available(_view) || !this.near(_world,_plan,_playerTile) ||
            typeof _wire != "string" || _wire.len() > 160 || typeof _worldDoc != "string" || _worldDoc.len() > 160)
            return false;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(_wire,59), world=c.pieces(_worldDoc,59);
        if (f.len() != 8 || f[0] != "WQ1" || f[1] != "seed="+_seed ||
            f[2].find("rev=") != 0 || !c.boundedDecimal(f[2].slice(4),"18446744073709551615") ||
            f[2].slice(4) == "0" || f[3] != "opponent="+_plan.Opponent ||
            f[4] != "x="+_plan.X || f[5] != "y="+_plan.Y || f[6] != "join=0" ||
            f[7].find("nonce=") != 0 || !c.boundedDecimal(f[7].slice(6),"2147483647") || f[7].slice(6) == "0" ||
            world.len() != 6 || world[0] != "W1" || world[2] != "seed="+_seed || world[4].find("B=") != 0)
            return false;
        local b=this.new("scripts/coop_world_sync").parsePair(world[4].slice(2));
        if (b == null || !_world.isValidTile(b.X,b.Y)) return false;
        local peerTile=_world.getTile(b.X,b.Y);
        return this.near(_world,_plan,peerTile);
        // The native authoritative session additionally rejects old revisions,
        // expired intent, duplicate commits and already reserved opponents.
    },

    function agreed(_view,_plan)
    {
        if (_view == null || _plan == null || _view.A.Id == "0" || _view.A.Id != _view.B.Id ||
            _view.A.Opponent != _plan.Opponent || _view.B.Opponent != _plan.Opponent ||
            _view.A.Authority != "party_B" || _view.B.Authority != "party_B" ||
            _view.A.Entry != 1 || _view.B.Entry != 0) return null;
        return _view.A.Id;
    }
};
