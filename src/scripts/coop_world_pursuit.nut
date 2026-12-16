// Native campaign pursuit for the local company. It never moves a remote
// marker, an NPC, or the shared clock. The caller owns the world action.
this.coop_world_pursuit <- {
    m={Goal=null, PlayerId=null, LastAttempt=-10.0, Pending=false},

    function stop( _player )
    {
        if (this.m.Pending && _player != null && _player.getID() == this.m.PlayerId)
            _player.setPath(null);
        this.m.Goal=null;
        this.m.PlayerId=null;
        this.m.Pending=false;
        this.m.LastAttempt=-10.0;
    },

    function chase( _player, _marker, _world, _const, _time, _clock, _range=2 )
    {
        if (_range != 1 && _range != 2) return "unavailable";
        if (_player == null || _marker == null || !_player.isAlive() || !_marker.isAlive())
        {
            this.stop(_player);
            return "unavailable";
        }
        if (_clock != "RUNNING") return "paused";
        if (this.m.Pending && this.m.PlayerId != _player.getID()) return "wrong-company";
        local here=_player.getTile(), target=_marker.getTile();
        if (here == null || target == null)
        {
            this.stop(_player);
            return "unavailable";
        }
        if (here.getDistanceTo(target) <= _range)
        {
            this.stop(_player);
            return "in-range";
        }
        local coords=target.Coords, key=coords.X+","+coords.Y;
        if (!_world.isValidTile(coords.X,coords.Y)) return "unavailable";
        local now=_time.getRealTimeF();
        if (this.m.Pending && this.m.Goal == key && now-this.m.LastAttempt < 5.0) return "moving";
        if (now-this.m.LastAttempt < 0.75) return "waiting";
        this.m.LastAttempt=now;
        local nav=_world.getNavigator(), settings=nav.createSettings();
        settings.ActionPointCosts=_const.World.TerrainTypeNavCost;
        settings.RoadMult=1.0/_const.World.MovementSettings.RoadMult;
        local path=nav.findPath(here,target,settings,0);
        if (path.isEmpty())
        {
            this.stop(_player);
            return "blocked";
        }
        _player.setPath(path);
        this.m.PlayerId=_player.getID();
        this.m.Goal=key;
        this.m.Pending=true;
        return "moving";
    }
};
