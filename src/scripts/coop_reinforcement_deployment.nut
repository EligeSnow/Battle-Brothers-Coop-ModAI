// Pure native-tile planner. Only the encounter controller may commit an
// authoritative receipt at a safe boundary. This module never spawns actors.
this.coop_reinforcement_deployment <- {
    function decimal( _text, _max )
    {
        if (typeof _text != "string" || _text.len() == 0 || _text.len() > _max.len() ||
            (_text.len() > 1 && _text[0] == 48)) return false;
        local cmp = 0;
        for (local i = 0; i < _text.len(); ++i)
        {
            local c = _text[i];
            if (c < 48 || c > 57) return false;
            if (cmp == 0 && _text.len() == _max.len() && c != _max[i])
                cmp = c < _max[i] ? -1 : 1;
        }
        return cmp <= 0 && _text != "0";
    },

    function plan( _q, _tactical, _const )
    {
        if (_q == null || _tactical == null || _const == null ||
            !_q.SafeBoundary || _q.Arena || _q.Completed || _q.AlreadyPresent ||
            _q.Assignment != _q.ActiveEncounter ||
            !this.decimal(_q.Assignment,"18446744073709551615") ||
            !this.decimal(_q.Epoch,"18446744073709551615") ||
            (_q.Company != "party_A" && _q.Company != "party_B") ||
            typeof _q.Edge != "integer" || _q.Edge < 1 || _q.Edge > 4 ||
            typeof _q.Slots != "array" || _q.Slots.len() == 0 || _q.Slots.len() > 20)
            return null;
        local slots = clone _q.Slots, prev = 0;
        foreach (slot in slots)
            if (typeof slot != "integer" || slot < 1 || slot > 64) return null;
        slots.sort();
        foreach (slot in slots)
        {
            if (slot <= prev) return null;
            prev = slot;
        }
        local size = _tactical.getMapSize();
        if (size == null || size.X < 3 || size.Y < 3 || size.X > 256 || size.Y > 256) return null;
        local horizontal = _q.Edge == 1 || _q.Edge == 3;
        local length = horizontal ? size.X : size.Y;
        local half = (length / 2).tointeger();
        local placements = [], used = {};
        local wire = "RF1;battle=" + _q.Assignment + ";epoch=" + _q.Epoch +
            ";company=" + _q.Company + ";edge=" + _q.Edge;
        for (local k = 0; k < length + 1 && placements.len() < slots.len(); ++k)
        {
            // Scan from the edge midpoint, alternating left/right. Exclude
            // corners so a deployment has exactly one canonical entry edge.
            local distance = ((k + 1) / 2).tointeger();
            local t = half + (k % 2 == 0 ? -distance : distance);
            if (t <= 0 || t >= length - 1) continue;
            local x = horizontal ? t : (_q.Edge == 2 ? size.X - 1 : 0);
            local y = horizontal ? (_q.Edge == 3 ? size.Y - 1 : 0) : t;
            local tile = _tactical.getTileSquare(x,y);
            if (tile == null || !tile.IsEmpty || tile.Type == _const.Tactical.TerrainType.Impassable ||
                tile.ID in used) continue;
            local row = { Slot=slots[placements.len()], X=x, Y=y, Tile=tile.ID };
            used[tile.ID] <- true;
            placements.push(row);
            // The engine's numeric tile handle is process-local. Only
            // canonical square coordinates may be compared across peers.
            wire += ";" + row.Slot + ":" + row.X + "," + row.Y;
        }
        if (placements.len() != slots.len()) return null; // Never split a company across commits.
        return { Receipt=wire, Placements=placements };
    },

    function resolveVerified( _q, _receipt, _tactical, _const )
    {
        if (typeof _receipt != "string" || _receipt.len() > 1024) return null;
        local plan = this.plan(_q,_tactical,_const);
        return plan != null && plan.Receipt == _receipt ? plan : null;
    }
};
