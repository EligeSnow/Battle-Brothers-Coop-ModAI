// Read-only NPC manifest for exact GOG 1.5.0.15. N1 records faction units by
// engine ID, faction, tile and troop count. It plans create/move/death changes
// but NEVER applies them: guest AI, engine IDs and serialized party state must
// be controlled before a host snapshot can safely mutate the world.
this.coop_npc_manifest <- {
    m = {
        ExpectedSeed = null,
        LastSequence = "0",
        LastText = null,
        LastPlan = null
    },

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
            if (_value[i] < 48 || _value[i] > 57) return false;
        if (_value.len() == 20)
        {
            local maxValue = "18446744073709551615";
            for (local i = 0; i < 20; i = ++i)
            {
                if (_value[i] > maxValue[i]) return false;
                if (_value[i] < maxValue[i]) break;
            }
        }
        return true;
    },

    function compareDecimal( _left, _right )
    {
        if (_left.len() != _right.len()) return _left.len() > _right.len() ? 1 : -1;
        for (local i = 0; i < _left.len(); i = ++i)
        {
            if (_left[i] > _right[i]) return 1;
            if (_left[i] < _right[i]) return -1;
        }
        return 0;
    },

    function parseInteger( _value, _minimum, _maximum )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 10)
            return null;
        local negative = _value[0] == 45;
        local begin = negative ? 1 : 0;
        if (begin == _value.len() ||
            (_value.len() - begin > 1 && _value[begin] == 48)) return null;
        local number = 0;
        local limit = negative ? -_minimum : _maximum;
        for (local i = begin; i < _value.len(); i = ++i)
        {
            local digit = _value[i] - 48;
            if (digit < 0 || digit > 9 || number > (limit - digit) / 10)
                return null;
            number = number * 10 + digit;
        }
        if (negative && number == 0) return null;
        local result = negative ? -number : number;
        return result >= _minimum && result <= _maximum ? result : null;
    },

    function splitStrict( _text, _separator, _maximumFields )
    {
        local fields = [];
        local begin = 0;
        for (local i = 0; i < _text.len(); i = ++i)
        {
            if (_text[i] == _separator)
            {
                if (fields.len() >= _maximumFields - 1) return null;
                fields.push(_text.slice(begin, i));
                begin = i + 1;
            }
        }
        fields.push(_text.slice(begin));
        return fields;
    },

    function configure( _seed )
    {
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (!this.validU64(_seed)) return false;
        if (this.m.ExpectedSeed != null) return this.m.ExpectedSeed == _seed;
        this.m.ExpectedSeed = _seed;
        return true;
    },

    function captureLocal()
    {
        if (this.World == null || this.World.FactionManager == null) return null;
        local records = [];
        local seen = {};
        foreach (faction in this.World.FactionManager.getFactions())
        {
            if (faction == null) continue;
            local factionId = faction.getID();
            if (typeof factionId != "integer" || factionId < 0 || factionId > 65535)
                return null;
            foreach (unit in faction.getUnits())
            {
                if (unit == null || !unit.isAlive()) continue;
                local tile = unit.getTile();
                if (tile == null) return null;
                local id = unit.getID();
                local x = tile.Coords.X;
                local y = tile.Coords.Y;
                local troops = unit.getTroops().len();
                if (typeof id != "integer" || id <= 0 || id > 1000000000 ||
                    typeof x != "integer" || x < -999999 || x > 999999 ||
                    typeof y != "integer" || y < -999999 || y > 999999 ||
                    troops < 0 || troops > 255 || id in seen || records.len() >= 512)
                    return null;
                seen[id] <- true;
                records.push({ ID = id, Faction = factionId,
                               X = x, Y = y, Troops = troops });
            }
        }
        records.sort(function( a, b ) { return a.ID < b.ID ? -1 : a.ID > b.ID ? 1 : 0; });
        return records;
    },

    function encodeLocal( _sequence )
    {
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (this.m.ExpectedSeed == null || !this.validU64(_sequence) ||
            _sequence == "0") return null;
        local records = this.captureLocal();
        if (records == null) return null;
        local text = "N1;seq=" + _sequence + ";seed=" + this.m.ExpectedSeed +
            ";count=" + records.len();
        foreach (record in records)
            text = text + ";" + record.ID + "," + record.Faction + "," +
                record.X + "," + record.Y + "," + record.Troops;
        return text;
    },

    function parseRecord( _text )
    {
        local fields = this.splitStrict(_text, 44, 5);
        if (fields == null || fields.len() != 5) return null;
        local id = this.parseInteger(fields[0], 1, 1000000000);
        local faction = this.parseInteger(fields[1], 0, 65535);
        local x = this.parseInteger(fields[2], -999999, 999999);
        local y = this.parseInteger(fields[3], -999999, 999999);
        local troops = this.parseInteger(fields[4], 0, 255);
        if (id == null || faction == null || x == null || y == null || troops == null)
            return null;
        if ("World" in this && this.World != null &&
            !this.World.isValidTile(x, y)) return null;
        return { ID = id, Faction = faction, X = x, Y = y, Troops = troops };
    },

    function planAgainstLocal( _remote )
    {
        local localRecords = this.captureLocal();
        if (localRecords == null) return null;
        local localById = {};
        local remoteById = {};
        foreach (record in localRecords) localById[record.ID] <- record;
        foreach (record in _remote) remoteById[record.ID] <- record;
        local plan = { Create = [], Move = [], Death = [], Conflict = [] };
        foreach (record in _remote)
        {
            if (!(record.ID in localById))
                plan.Create.push(record);
            else
            {
                local current = localById[record.ID];
                if (record.Faction != current.Faction || record.Troops != current.Troops)
                    plan.Conflict.push({ Host = record, Local = current });
                else if (record.X != current.X || record.Y != current.Y)
                    plan.Move.push({ Host = record, Local = current });
            }
        }
        foreach (record in localRecords)
            if (!(record.ID in remoteById)) plan.Death.push(record);
        return plan;
    },

    function acceptRemote( _text )
    {
        if (this.m.ExpectedSeed == null || typeof _text != "string" ||
            _text.len() > 16384) return null;
        local fields = this.splitStrict(_text, 59, 516);
        if (fields == null || fields.len() < 4 || fields[0] != "N1" ||
            fields[1].slice(0, 4) != "seq=" ||
            fields[2] != "seed=" + this.m.ExpectedSeed ||
            fields[3].slice(0, 6) != "count=") return null;
        local sequence = fields[1].slice(4);
        if (!this.validU64(sequence) || sequence == "0") return null;
        local order = this.compareDecimal(sequence, this.m.LastSequence);
        if (order == 0) return _text == this.m.LastText ? this.m.LastPlan : null;
        if (order < 0) return null;
        local count = this.parseInteger(fields[3].slice(6), 0, 512);
        if (count == null || fields.len() != count + 4) return null;
        local records = [];
        local lastId = 0;
        for (local i = 4; i < fields.len(); i = ++i)
        {
            local record = this.parseRecord(fields[i]);
            if (record == null || record.ID <= lastId) return null;
            lastId = record.ID;
            records.push(record);
        }
        local plan = this.planAgainstLocal(records);
        if (plan == null) return null;
        this.m.LastSequence = sequence;
        this.m.LastText = _text;
        this.m.LastPlan = plan;
        return plan;
    }
};
