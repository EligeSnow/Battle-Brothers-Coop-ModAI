// Read-only witness for the exact GOG 1.5.0.15 world script layer.
// It detects divergence; it never mutates NPCs, contracts, time or RNG.
// WD1 is a diagnostic checksum, not a save format or cryptographic proof.
this.coop_world_digest <- {
    function newSection()
    {
        return { Count = 0, A = 0, B = 0 };
    },

    function hashRecord( _text, _seed, _factor, _modulus )
    {
        local hash = _seed;
        for (local i = 0; i < _text.len(); i = ++i)
            hash = (hash * _factor + _text[i]) % _modulus;
        return hash;
    },

    function addRecord( _section, _text )
    {
        if (typeof _text != "string" || _text.len() > 256 ||
            _section.Count >= 10000) return false;
        _section.Count = _section.Count + 1;
        _section.A = (_section.A + this.hashRecord(_text, 17, 131, 10000019)) % 10000019;
        _section.B = (_section.B + this.hashRecord(_text, 29, 137, 10000079)) % 10000079;
        return true;
    },

    function sectionText( _section )
    {
        return "" + _section.Count + ":" + _section.A + ":" + _section.B;
    },

    function capture()
    {
        if (this.World == null || this.World.EntityManager == null ||
            this.World.FactionManager == null || this.World.Contracts == null)
            return null;

        // The global world clock and offers belong to the shared world. The
        // active contract and player reputation remain private per company.
        local time = this.World.getTime();
        local virtualTime = this.Time.getVirtualTimeF();
        if (time == null || typeof time.Days != "integer" ||
            (typeof virtualTime != "float" && typeof virtualTime != "integer") ||
            virtualTime < 0 || virtualTime > 1000000000)
            return null;

        local factions = this.newSection();
        local settlements = this.newSection();
        local locations = this.newSection();
        local units = this.newSection();
        local offers = this.newSection();
        local deadlines = this.newSection();

        foreach (faction in this.World.FactionManager.getFactions())
        {
            if (faction == null) continue;
            if (!this.addRecord(factions,
                "" + faction.getID() + "," + faction.getType())) return null;
            foreach (unit in faction.getUnits())
            {
                if (unit == null || !unit.isAlive()) continue;
                local tile = unit.getTile();
                if (tile == null) return null;
                if (!this.addRecord(units,
                    "" + faction.getID() + "," + unit.getID() + "," +
                    tile.Coords.X + "," + tile.Coords.Y)) return null;
            }
        }

        foreach (settlement in this.World.EntityManager.getSettlements())
        {
            if (settlement == null || !settlement.isAlive()) continue;
            local tile = settlement.getTile();
            if (tile == null) return null;
            if (!this.addRecord(settlements,
                "" + settlement.getID() + "," + settlement.getFaction() + "," +
                tile.Coords.X + "," + tile.Coords.Y)) return null;
        }

        foreach (location in this.World.EntityManager.getLocations())
        {
            if (location == null || !location.isAlive()) continue;
            local tile = location.getTile();
            if (tile == null) return null;
            if (!this.addRecord(locations,
                "" + location.getID() + "," + location.getTypeID() + "," +
                tile.Coords.X + "," + tile.Coords.Y)) return null;
        }

        foreach (contract in this.World.Contracts.getOpenContracts())
        {
            if (contract == null || !contract.isValid()) continue;
            local identity = "" + contract.getID() + "," + contract.getType() + "," +
                contract.getFaction();
            if (!this.addRecord(offers, identity) ||
                !this.addRecord(deadlines,
                    identity + "," + contract.m.TimeOut.tointeger())) return null;
        }

        return {
            Day = time.Days,
            IsDaytime = time.IsDaytime,
            VirtualSecond = virtualTime.tointeger(),
            Factions = factions,
            Settlements = settlements,
            Locations = locations,
            Units = units,
            Offers = offers,
            Deadlines = deadlines
        };
    },

    function encode( _state )
    {
        if (_state == null) return null;
        return "WD1;day=" + _state.Day +
            ";daytime=" + (_state.IsDaytime ? "1" : "0") +
            ";vt=" + _state.VirtualSecond +
            ";f=" + this.sectionText(_state.Factions) +
            ";s=" + this.sectionText(_state.Settlements) +
            ";l=" + this.sectionText(_state.Locations) +
            ";u=" + this.sectionText(_state.Units) +
            ";c=" + this.sectionText(_state.Offers) +
            ";d=" + this.sectionText(_state.Deadlines);
    }
};
