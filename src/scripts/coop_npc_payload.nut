// Read-only capture of the exact 1.5.0.15 party/world_entity Squirrel save
// callback stream plus engine-visible identity/position metadata. No call to
// onDeserialize, spawnEntity, setPos or any other world mutation is made here.
// The native engine's own entity fields are NOT captured by onSerialize.
this.coop_npc_payload <- {
    LastError = null,

    function fail( _reason )
    {
        this.LastError = _reason;
        return null;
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

    function parseInteger( _value, _minimum, _maximum )
    {
        if (typeof _value != "string" || _value.len() == 0)
            return null;
        local negative = _value[0] == 45;
        // A signed 10-digit magnitude needs 11 characters including '-'.
        // Keep the positive limit at 10 and check the magnitude before each
        // multiplication so no Squirrel integer can overflow.
        if (_value.len() > (negative ? 11 : 10)) return null;
        local begin = negative ? 1 : 0;
        if (begin == _value.len() ||
            (_value.len() - begin > 1 && _value[begin] == 48)) return null;
        local value = 0;
        local limit = negative ? -_minimum : _maximum;
        for (local i = begin; i < _value.len(); i = ++i)
        {
            local digit = _value[i] - 48;
            if (digit < 0 || digit > 9 || value > (limit - digit) / 10)
                return null;
            value = value * 10 + digit;
        }
        if (negative && value == 0) return null;
        value = negative ? -value : value;
        return value >= _minimum && value <= _maximum ? value : null;
    },

    function floatText( _value )
    {
        if ((typeof _value != "float" && typeof _value != "integer") ||
            _value != _value || _value < -1.0e30 || _value > 1.0e30)
            return null;
        return format("%.9g", _value.tofloat());
    },

    function parseFloat( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 25)
            return null;
        local value = _value.tofloat();
        return this.floatText(value) == _value ? value : null;
    },

    function hexEncode( _text )
    {
        local hex = "0123456789ABCDEF";
        local result = "";
        for (local i = 0; i < _text.len(); i = ++i)
        {
            local value = _text[i];
            result = result + hex.slice((value >> 4) & 15, ((value >> 4) & 15) + 1) +
                hex.slice(value & 15, (value & 15) + 1);
        }
        return result;
    },

    function hexDecode( _text )
    {
        if (_text.len() % 2 != 0 || _text.len() > 8192) return null;
        local result = "";
        local hex = "0123456789ABCDEF";
        for (local i = 0; i < _text.len(); i += 2)
        {
            local hi = hex.find(_text.slice(i, i + 1));
            local lo = hex.find(_text.slice(i + 1, i + 2));
            if (hi == null || lo == null) return null;
            result = result + format("%c", hi * 16 + lo);
        }
        return result;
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

    function newWriter()
    {
        return {
            Fields = [],
            Bytes = 0,
            PendingType = 0,
            function append( _type, _value )
            {
                this.PendingType = _type;
                if (this.Fields.len() >= 4096) throw "NPC_PAYLOAD_TOO_MANY_FIELDS";
                this.Fields.push({ Type = _type, Value = _value });
                this.Bytes += _type == 9 ? _value.len() : 8;
                if (this.Bytes > 262144) throw "NPC_PAYLOAD_TOO_LARGE";
            },
            function integer( _type, _value, _min, _max )
            {
                this.PendingType = _type;
                // Vanilla occasionally passes whole-number floats to an
                // integer stream method. The native stream narrows those
                // values; keep the callback capture lossless in that case.
                if (typeof _value == "float" && _value == _value &&
                    _value >= _min && _value <= _max &&
                    _value == _value.tointeger())
                    _value = _value.tointeger();
                if (typeof _value != "integer" || _value < _min || _value > _max)
                    throw "NPC_PAYLOAD_BAD_INTEGER:type=" + _type +
                        ":kind=" + typeof _value + ":value=" + _value;
                this.append(_type, _value);
            },
            function writeU8( _value ) { this.integer(1, _value, 0, 255); },
            function writeI8( _value ) { this.integer(2, _value, -128, 127); },
            function writeU16( _value ) { this.integer(3, _value, 0, 65535); },
            function writeI16( _value ) { this.integer(4, _value, -32768, 32767); },
            // Squirrel integers are already 32-bit; retain the exact bit
            // pattern, including signed presentation of a U32 value.
            function writeU32( _value ) { if (typeof _value != "integer") throw "NPC_PAYLOAD_BAD_U32"; this.append(5, _value); },
            function writeI32( _value ) { if (typeof _value != "integer") throw "NPC_PAYLOAD_BAD_I32"; this.append(6, _value); },
            function writeF32( _value )
            {
                this.PendingType = 7;
                if ((typeof _value != "float" && typeof _value != "integer") ||
                    _value != _value || _value < -1.0e30 || _value > 1.0e30)
                    throw "NPC_PAYLOAD_BAD_F32:kind=" + typeof _value +
                        ":value=" + _value;
                this.append(7, _value.tofloat());
            },
            function writeBool( _value )
            {
                this.PendingType = 8;
                if (typeof _value != "bool")
                    throw "NPC_PAYLOAD_BAD_BOOL:kind=" + typeof _value;
                this.append(8, _value);
            },
            function writeString( _value )
            {
                this.PendingType = 9;
                if (typeof _value != "string" || _value.len() > 4096)
                    throw "NPC_PAYLOAD_BAD_STRING:kind=" + typeof _value;
                this.append(9, _value);
            }
        };
    },

    function capture( _entity )
    {
        this.LastError = null;
        if (_entity == null) return this.fail("capture:entity-null");
        try
        {
            if (!_entity.isAlive()) return this.fail("capture:entity-dead");
            if (_entity.m.IsPlayer) return this.fail("capture:player-party");
            if (_entity.getTroops().len() > 255)
                return this.fail("capture:troops-over-255");
            if (_entity.m.Inventory.len() > 255)
                return this.fail("capture:inventory-over-255");
            if (_entity.m.Controller != null &&
                _entity.m.Controller.m.Orders.len() > 255)
                return this.fail("capture:orders-over-255");
            local id = _entity.getID();
            local faction = _entity.getFaction();
            local tile = _entity.getTile();
            local pos = _entity.getPos();
            if (typeof id != "integer" || id <= 0 || id > 1000000000)
                return this.fail("capture:invalid-id");
            if (typeof faction != "integer" || faction < 0 || faction > 65535)
                return this.fail("capture:invalid-faction");
            if (pos == null || this.floatText(pos.X) == null ||
                this.floatText(pos.Y) == null)
                return this.fail("capture:invalid-position");
            if (tile == null || typeof tile.Coords.X != "integer" ||
                typeof tile.Coords.Y != "integer" ||
                tile.Coords.X < -999999 || tile.Coords.X > 999999 ||
                tile.Coords.Y < -999999 || tile.Coords.Y > 999999)
                return this.fail("capture:invalid-tile");
            local writer = this.newWriter();
            try { _entity.onSerialize(writer); }
            catch (e)
            {
                return this.fail("capture:serialize:" + e +
                    ":writer-type=" + writer.PendingType +
                    ":fields=" + writer.Fields.len());
            }
            return {
                ID = id, Faction = faction,
                PosX = pos.X.tofloat(), PosY = pos.Y.tofloat(),
                TileX = tile.Coords.X, TileY = tile.Coords.Y,
                Fields = writer.Fields
            };
        }
        catch (e) { return this.fail("capture:exception:" + e); }
    },

    function encode( _state, _sequence, _seed )
    {
        this.LastError = null;
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (_state == null || !this.validU64(_sequence) || _sequence == "0" ||
            !this.validU64(_seed) || typeof _state.Fields != "array" ||
            _state.Fields.len() > 4096 ||
            typeof _state.ID != "integer" || _state.ID <= 0 ||
            _state.ID > 1000000000 ||
            typeof _state.Faction != "integer" || _state.Faction < 0 ||
            _state.Faction > 65535 ||
            typeof _state.TileX != "integer" ||
            typeof _state.TileY != "integer" ||
            _state.TileX < -999999 || _state.TileX > 999999 ||
            _state.TileY < -999999 || _state.TileY > 999999)
            return this.fail("encode:invalid-header");
        local px = this.floatText(_state.PosX);
        local py = this.floatText(_state.PosY);
        if (px == null || py == null)
            return this.fail("encode:invalid-position");
        local text = "NPS1;seq=" + _sequence + ";seed=" + _seed +
            ";id=" + _state.ID + ";f=" + _state.Faction +
            ";px=" + px + ";py=" + py +
            ";tx=" + _state.TileX + ";ty=" + _state.TileY +
            ";n=" + _state.Fields.len();
        for (local i = 0; i < _state.Fields.len(); i = ++i)
        {
            local entry = _state.Fields[i];
            local value = null;
            if (entry.Type == 9 && typeof entry.Value == "string" &&
                entry.Value.len() <= 4096) value = this.hexEncode(entry.Value);
            else if (entry.Type == 8 && typeof entry.Value == "bool")
                value = entry.Value ? "1" : "0";
            else if (entry.Type == 7) value = this.floatText(entry.Value);
            else if (entry.Type >= 1 && entry.Type <= 6 &&
                     typeof entry.Value == "integer") value = "" + entry.Value;
            if (value == null)
                return this.fail("encode:invalid-field:index=" + i +
                    ":type=" + entry.Type);
            text = text + ";" + entry.Type + ":" + value;
            if (text.len() > 524288)
                return this.fail("encode:too-large");
        }
        return text;
    },

    function decode( _text, _expectedSeed )
    {
        this.LastError = null;
        if (typeof _expectedSeed == "integer") _expectedSeed = "" + _expectedSeed;
        if (typeof _text != "string" || _text.len() > 524288 ||
            !this.validU64(_expectedSeed))
            return this.fail("decode:invalid-input");
        local fields = this.splitStrict(_text, 59, 4106);
        if (fields == null || fields.len() < 10 || fields[0] != "NPS1" ||
            fields[1].slice(0, 4) != "seq=" ||
            fields[2] != "seed=" + _expectedSeed ||
            fields[3].slice(0, 3) != "id=" ||
            fields[4].slice(0, 2) != "f=" ||
            fields[5].slice(0, 3) != "px=" ||
            fields[6].slice(0, 3) != "py=" ||
            fields[7].slice(0, 3) != "tx=" ||
            fields[8].slice(0, 3) != "ty=" ||
            fields[9].slice(0, 2) != "n=")
            return this.fail("decode:invalid-header");
        local sequence = fields[1].slice(4);
        local id = this.parseInteger(fields[3].slice(3), 1, 1000000000);
        local faction = this.parseInteger(fields[4].slice(2), 0, 65535);
        local px = this.parseFloat(fields[5].slice(3));
        local py = this.parseFloat(fields[6].slice(3));
        local tx = this.parseInteger(fields[7].slice(3), -999999, 999999);
        local ty = this.parseInteger(fields[8].slice(3), -999999, 999999);
        local count = this.parseInteger(fields[9].slice(2), 0, 4096);
        if (!this.validU64(sequence) || sequence == "0" || id == null ||
            faction == null || px == null || py == null || tx == null ||
            ty == null || count == null || fields.len() != count + 10)
            return this.fail("decode:invalid-metadata-or-count");
        local writer = this.newWriter();
        try
        {
            for (local i = 10; i < fields.len(); i = ++i)
            {
                local colon = fields[i].find(":");
                if (colon == null || colon != 1)
                    return this.fail("decode:invalid-field-syntax:index=" + i);
                local type = this.parseInteger(fields[i].slice(0, 1), 1, 9);
                local value = fields[i].slice(2);
                if (type == null)
                    return this.fail("decode:invalid-field-type:index=" + i);
                if (type == 1) writer.writeU8(this.parseInteger(value, 0, 255));
                else if (type == 2) writer.writeI8(this.parseInteger(value, -128, 127));
                else if (type == 3) writer.writeU16(this.parseInteger(value, 0, 65535));
                else if (type == 4) writer.writeI16(this.parseInteger(value, -32768, 32767));
                else if (type == 5 || type == 6)
                {
                    // The magnitude 2147483648 cannot be accumulated as a
                    // positive Squirrel int, but its signed value is valid.
                    local number = value == "-2147483648"
                        ? value.tointeger()
                        : this.parseInteger(value, -2147483647, 2147483647);
                    if (number == null)
                        return this.fail("decode:invalid-i32:index=" + i);
                    if (type == 5) writer.writeU32(number);
                    else writer.writeI32(number);
                }
                else if (type == 7)
                {
                    local number = this.parseFloat(value);
                    if (number == null)
                        return this.fail("decode:invalid-f32:index=" + i);
                    writer.writeF32(number);
                }
                else if (type == 8)
                {
                    if (value != "0" && value != "1")
                        return this.fail("decode:invalid-bool:index=" + i);
                    writer.writeBool(value == "1");
                }
                else
                {
                    local decoded = this.hexDecode(value);
                    if (decoded == null)
                        return this.fail("decode:invalid-string:index=" + i);
                    writer.writeString(decoded);
                }
            }
        }
        catch (e) { return this.fail("decode:writer-exception:" + e); }
        return { Sequence = sequence, Seed = _expectedSeed, ID = id,
                 Faction = faction, PosX = px, PosY = py,
                 TileX = tx, TileY = ty, Fields = writer.Fields };
    }
};
