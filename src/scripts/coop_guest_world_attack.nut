// Selection state for a guest clicking a verified hostile marker. No
// nickname or guest-local world ID is ever sent as the host's enemy identity.
this.coop_guest_world_attack <- {
    m={Target=null, LastNonce=0, Intent=null, Status="idle"},

    function clear( _status="idle" )
    {
        this.m.Target=null;
        this.m.Intent=null;
        this.m.Status=_status;
    },

    function select( _q, _time )
    {
        if (_q == null || _time == null || _q.Role != "party_B" || _q.Marker == null ||
            !_q.Marker.isAlive() || !_q.Marker.isParty() || _q.View == null || _q.View.B.Id != "0" ||
            !_q.VerifiedHostile || _q.LocalMarkerId != _q.Marker.getID() ||
            typeof _q.HostOpponent != "string") return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (!codec.boundedDecimal(_q.HostOpponent,"2147483647") || _q.HostOpponent == "0" ||
            (_q.Reinforce && (_q.View.A.Id == "0" || _q.View.A.Opponent != _q.HostOpponent)) ||
            (!_q.Reinforce && _q.View.A.Id != "0" && _q.View.A.Opponent == _q.HostOpponent))
            return false;
        this.m.Target={ Marker=_q.Marker, MarkerId=_q.LocalMarkerId, HostId=_q.HostOpponent,
            Join=_q.Reinforce ? _q.View.A.Id : "0", Started=_time.getRealTimeF() };
        this.m.Intent=null;
        this.m.Status="approaching";
        return true;
    },

    function update( _root, _world, _time, _player )
    {
        if (this.m.Target == null) return this.m.Status;
        local target=this.m.Target;
        if (_time.getRealTimeF()-target.Started > 20.0)
        {
            this.clear("expired");
            return this.m.Status;
        }
        local codec=this.new("scripts/coop_encounter_snapshot");
        local view=codec.decode(_root.coopNativeEncounterSnapshot());
        if (view == null) return this.m.Status;
        if (view.B.Id != "0")
        {
            this.clear(view.B.Opponent == target.HostId && (target.Join == "0" || target.Join == view.B.Id)
                ? "assigned" : "busy");
            return this.m.Status;
        }
        if (target.Join != "0" && (view.A.Id != target.Join || view.A.Opponent != target.HostId))
        {
            this.clear("changed");
            return this.m.Status;
        }
        if (target.Marker == null || !target.Marker.isAlive() || target.Marker.getID() != target.MarkerId)
        {
            this.clear("missing");
            return this.m.Status;
        }
        if (this.m.Intent != null) return this.m.Status; // already submitted
        local tile=target.Marker.getTile(), here=_player == null ? null : _player.getTile();
        if (tile == null || here == null || here.getDistanceTo(tile) > 2) return this.m.Status;
        local pos=here.Coords, dst=tile.Coords;
        if (!_world.isValidTile(dst.X,dst.Y) || !_world.isValidTile(pos.X,pos.Y))
        {
            this.clear("invalid-map");
            return this.m.Status;
        }
        local state=codec.pieces(_root.coopNativeWorldSnapshot(),59);
        if (state.len() != 6 || state[4] != "B="+pos.X+","+pos.Y)
            return "await-position"; // campaign host has not seen our arrival yet
        if (this.m.LastNonce >= 2147483647)
        {
            this.clear("exhausted");
            return this.m.Status;
        }
        local nonce=this.m.LastNonce+1;
        local wire="WQ1;seed="+_root.coopNativeSessionSeed()+";rev="+view.Revision+
            ";opponent="+target.HostId+";x="+dst.X+";y="+dst.Y+";join="+target.Join+";nonce="+nonce;
        if (_root.coopNativePublishWorldEncounter(wire) != "QUEUED") return "await-session";
        this.m.LastNonce=nonce;
        this.m.Intent=wire;
        this.m.Status="requested";
        return this.m.Status;
    }
};
