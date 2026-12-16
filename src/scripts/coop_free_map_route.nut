// Read-only route admission for the isolated free-map QA neighborhood.
// Native pathfinding still decides traversability. No player or world mutations.
this.coop_free_map_route <- {
    function coord( _value )
    {
        return typeof _value == "integer" && _value >= -999999 && _value <= 999999;
    },

    function pair( _tile )
    {
        return typeof _tile == "table" && "X" in _tile && "Y" in _tile &&
            this.coord(_tile.X) && this.coord(_tile.Y);
    },

    function inside( _tile, _min, _max )
    {
        return _tile.X >= _min.X && _tile.X <= _max.X &&
            _tile.Y >= _min.Y && _tile.Y <= _max.Y;
    },

    function evaluate( _state, _from, _to, _min, _max )
    {
        if (typeof _state != "table" || !this.pair(_from) || !this.pair(_to) ||
            !this.pair(_min) || !this.pair(_max) || _min.X > _max.X || _min.Y > _max.Y ||
            _max.X-_min.X > 12 || _max.Y-_min.Y > 12 ||
            !("Phase" in _state && "Peer" in _state && "Menu" in _state &&
              "TargetKnown" in _state && "Escorting" in _state))
            return "INVALID";
        if (_state.Peer != "LIVE") return "NO_PEER";
        if (_state.Phase != "WORLD" || _state.Menu != false || _state.Escorting != false)
            return "BUSY";
        if (!this.inside(_from,_min,_max) || !this.inside(_to,_min,_max))
            return "OUTSIDE_TEST_AREA";
        if (_state.TargetKnown != true) return "UNKNOWN_TILE";
        if (_from.X == _to.X && _from.Y == _to.Y) return "STOP";
        return "ROUTE";
    }
};
