// Typed, bounded adapter for the exact 1.5.0.15 contract save methods.
// It captures one complete onSerialize stream without applying it to a world.
// CO1 is transport data, not a playable contract replication protocol.
this.coop_contract_stream <- {
    LastCaptureError = null,
    LastSetRevision = "0",
    LastSetText = null,

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
            if (_value[i] < 48 || _value[i] > 57) return false;
        if (_value.len() == 20)
        {
            local maxU64 = "18446744073709551615";
            for (local i = 0; i < 20; i = ++i)
            {
                if (_value[i] > maxU64[i]) return false;
                if (_value[i] < maxU64[i]) break;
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
    function validInteger( _value, _minimum, _maximum )
    {
        return typeof _value == "integer" && _value >= _minimum && _value <= _maximum;
    },

    function validString( _value, _maximum )
    {
        if (typeof _value != "string" || _value.len() > _maximum) return false;
        for (local i = 0; i < _value.len(); i = ++i)
            if (_value[i] == 0) return false;
        return true;
    },

    function validContractType( _value )
    {
        if (!this.validString(_value, 128) || _value.len() <= 9 ||
            _value.slice(0, 9) != "contract.") return false;
        for (local i = 9; i < _value.len(); i = ++i)
        {
            local c = _value[i];
            if (!((c >= 97 && c <= 122) || (c >= 48 && c <= 57) ||
                c == 95 || c == 46)) return false;
        }
        return true;
    },

    function validValue( _kind, _value )
    {
        if (_kind == "8") return this.validInteger(_value, 0, 255);
        if (_kind == "h") return this.validInteger(_value, 0, 65535);
        if (_kind == "u") return this.validInteger(_value, 0, 2147483647);
        if (_kind == "i") return this.validInteger(_value, -2147483647, 2147483647);
        if (_kind == "b") return typeof _value == "bool";
        if (_kind == "f") return (typeof _value == "float" || typeof _value == "integer") &&
            _value >= -1000000000 && _value <= 1000000000;
        if (_kind == "s") return this.validString(_value, 4096);
        return false;
    },

    function newWriter()
    {
        local owner = this;
        return {
            Items = [],
            Used = 0,
            function add( _kind, _value )
            {
                if (!owner.validValue(_kind, _value) || this.Items.len() >= 1024)
                    throw "COOP_CONTRACT_STREAM_VALUE_INVALID kind=" + _kind +
                        " type=" + typeof _value;
                this.Used += _kind == "s" ? _value.len() + 8 : 16;
                if (this.Used > 16384) throw "COOP_CONTRACT_STREAM_TOO_LARGE";
                this.Items.push({ Kind = _kind, Value = _value });
            },
            function writeU8( _value ) { this.add("8", _value); },
            function writeU16( _value ) { this.add("h", _value); },
            function writeU32( _value ) { this.add("u", _value); },
            function writeI32( _value ) { this.add("i", _value); },
            function writeF32( _value ) { this.add("f", _value); },
            function writeBool( _value ) { this.add("b", _value); },
            function writeString( _value ) { this.add("s", _value); }
        };
    },

    function captureOffer( _contract )
    {
        this.LastCaptureError = null;
        if (_contract == null || !this.validInteger(_contract.ClassNameHash,
            -2147483647, 2147483647) ||
            !this.validInteger(_contract.getID(), 1, 2147483647) ||
            !this.validInteger(_contract.getFaction(), 0, 255) ||
            !this.validContractType(_contract.getType()))
        {
            this.LastCaptureError = "COOP_CONTRACT_METADATA_INVALID";
            return null;
        }
        local writer = this.newWriter();
        try { _contract.onSerialize(writer); }
        catch (e) { this.LastCaptureError = "" + e; return null; }
        return {
            Hash = _contract.ClassNameHash,
            ID = _contract.getID(),
            Type = _contract.getType(),
            Faction = _contract.getFaction(),
            Items = writer.Items
        };
    },

    function captureAllOpenOffers()
    {
        if (this.World == null || this.World.Contracts == null) return null;
        local contracts = this.World.Contracts.getOpenContracts();
        if (contracts == null || contracts.len() > 256) return null;
        local result = {
            Total = 0,
            Captured = 0,
            Bytes = 0,
            MaxBytes = 0,
            Offers = [],
            Failures = []
        };
        local seen = {};
        foreach (contract in contracts)
        {
            result.Total = result.Total + 1;
            local offer = this.captureOffer(contract);
            if (offer == null)
            {
                result.Failures.push(this.LastCaptureError);
                continue;
            }
            local idKey = "" + offer.ID;
            if (seen.rawin(idKey))
            {
                result.Failures.push("COOP_CONTRACT_DUPLICATE_ID");
                continue;
            }
            seen.rawset(idKey, true);
            local wire = this.encodeOffer(offer);
            if (wire == null)
            {
                result.Failures.push("COOP_CONTRACT_WIRE_TOO_LARGE_OR_INVALID");
                continue;
            }
            result.Captured = result.Captured + 1;
            result.Bytes = result.Bytes + wire.len();
            if (wire.len() > result.MaxBytes) result.MaxBytes = wire.len();
            result.Offers.push({ ID = offer.ID, Type = offer.Type,
                                 Hash = offer.Hash, Bytes = wire.len(), Wire = wire });
        }
        return result;
    },

    function encodeHex( _value )
    {
        local digits = "0123456789ABCDEF";
        local result = "";
        for (local i = 0; i < _value.len(); i = ++i)
        {
            local byte = _value[i];
            result += digits.slice(byte >> 4, (byte >> 4) + 1);
            result += digits.slice(byte & 15, (byte & 15) + 1);
        }
        return result;
    },

    function hexDigit( _byte )
    {
        if (_byte >= 48 && _byte <= 57) return _byte - 48;
        if (_byte >= 65 && _byte <= 70) return _byte - 55;
        return null;
    },

    function decodeHex( _value )
    {
        if (typeof _value != "string" || _value.len() % 2 != 0 ||
            _value.len() > 8192) return null;
        local result = "";
        for (local i = 0; i < _value.len(); i += 2)
        {
            local hi = this.hexDigit(_value[i]);
            local lo = this.hexDigit(_value[i + 1]);
            if (hi == null || lo == null || (hi == 0 && lo == 0)) return null;
            result += format("%c", hi * 16 + lo);
        }
        return result;
    },

    function parseNumber( _text, _maximum, _signed = false )
    {
        if (typeof _text != "string" || _text.len() == 0) return null;
        local negative = _signed && _text[0] == 45;
        local digits = negative ? _text.slice(1) : _text;
        if (digits.len() == 0 || (digits.len() > 1 && digits[0] == 48) ||
            (negative && digits == "0") ||
            digits.len() > _maximum.len() ||
            (digits.len() == _maximum.len() && digits > _maximum)) return null;
        for (local i = 0; i < digits.len(); i = ++i)
            if (digits[i] < 48 || digits[i] > 57) return null;
        local value = digits.tointeger();
        return negative ? -value : value;
    },

    function parseFloat( _text )
    {
        if (typeof _text != "string" || _text.len() == 0 ||
            _text.len() > 24) return null;
        for (local i = 0; i < _text.len(); i = ++i)
        {
            local c = _text[i];
            if (!((c >= 48 && c <= 57) || c == 45 || c == 43 ||
                c == 46 || c == 101 || c == 69)) return null;
        }
        local value;
        try { value = _text.tofloat(); }
        catch (e) { return null; }
        if (!this.validValue("f", value) || format("%.9g", value) != _text)
            return null;
        return value;
    },

    function encodeOffer( _offer )
    {
        if (_offer == null || !this.validInteger(_offer.Hash, -2147483647, 2147483647) ||
            !this.validInteger(_offer.ID, 1, 2147483647) ||
            !this.validInteger(_offer.Faction, 0, 255) ||
            !this.validContractType(_offer.Type) ||
            typeof _offer.Items != "array" || _offer.Items.len() > 1024) return null;
        local result = "CO1;hash=" + _offer.Hash + ";id=" + _offer.ID +
            ";type=" + this.encodeHex(_offer.Type) +
            ";faction=" + _offer.Faction + ";count=" + _offer.Items.len();
        foreach (item in _offer.Items)
        {
            if (!this.validValue(item.Kind, item.Value)) return null;
            local value = item.Kind == "s" ? this.encodeHex(item.Value) :
                item.Kind == "b" ? (item.Value ? "1" : "0") :
                item.Kind == "f" ? format("%.9g", item.Value) : "" + item.Value;
            result += ";" + item.Kind + "," + value;
            if (result.len() > 16000) return null;
        }
        return result;
    },

    function decodeOffer( _text )
    {
        if (typeof _text != "string" || _text.len() > 16000) return null;
        local fields = [];
        local start = 0;
        for (local i = 0; i < _text.len(); i = ++i)
            if (_text[i] == 59)
            {
                fields.push(_text.slice(start, i));
                start = i + 1;
            }
        fields.push(_text.slice(start));
        if (fields.len() < 6 || fields[0] != "CO1" ||
            fields[1].slice(0, 5) != "hash=" ||
            fields[2].slice(0, 3) != "id=" ||
            fields[3].slice(0, 5) != "type=" ||
            fields[4].slice(0, 8) != "faction=" ||
            fields[5].slice(0, 6) != "count=") return null;
        local hash = this.parseNumber(fields[1].slice(5), "2147483647", true);
        local id = this.parseNumber(fields[2].slice(3), "2147483647");
        local type = this.decodeHex(fields[3].slice(5));
        local faction = this.parseNumber(fields[4].slice(8), "255");
        local count = this.parseNumber(fields[5].slice(6), "1024");
        if (hash == null || id == null || id == 0 ||
            !this.validContractType(type) || faction == null || count == null ||
            fields.len() != 6 + count) return null;
        local items = [];
        for (local i = 6; i < fields.len(); i = ++i)
        {
            local token = fields[i];
            if (token.len() < 2 || token[1] != 44) return null;
            local kind = token.slice(0, 1);
            local raw = token.slice(2);
            local value = null;
            if (kind == "s") value = this.decodeHex(raw);
            else if (kind == "b")
            {
                if (raw != "0" && raw != "1") return null;
                value = raw == "1";
            }
            else if (kind == "f") value = this.parseFloat(raw);
            else if (kind == "8") value = this.parseNumber(raw, "255");
            else if (kind == "h") value = this.parseNumber(raw, "65535");
            else if (kind == "u") value = this.parseNumber(raw, "2147483647");
            else if (kind == "i") value = this.parseNumber(raw, "2147483647", true);
            if (value == null || !this.validValue(kind, value)) return null;
            items.push({ Kind = kind, Value = value });
        }
        local offer = { Hash = hash, ID = id, Type = type,
                        Faction = faction, Items = items };
        return this.encodeOffer(offer) == _text ? offer : null;
    },

    function newReader( _offer )
    {
        if (_offer == null || typeof _offer.Items != "array") return null;
        return {
            Items = _offer.Items,
            Index = 0,
            function next( _kind )
            {
                if (this.Index >= this.Items.len() ||
                    this.Items[this.Index].Kind != _kind)
                    throw "COOP_CONTRACT_STREAM_TYPE_MISMATCH";
                return this.Items[this.Index++].Value;
            },
            function readU8() { return this.next("8"); },
            function readU16() { return this.next("h"); },
            function readU32() { return this.next("u"); },
            function readI32() { return this.next("i"); },
            function readF32() { return this.next("f"); },
            function readBool() { return this.next("b"); },
            function readString() { return this.next("s"); },
            function isAtEnd() { return this.Index == this.Items.len(); }
        };
    },

    function encodeAll( _capture, _seed, _revision )
    {
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (typeof _revision == "integer") _revision = "" + _revision;
        if (!this.validU64(_seed) || !this.validU64(_revision) ||
            _revision == "0" || _capture == null ||
            typeof _capture.Offers != "array" ||
            _capture.Total != _capture.Captured ||
            _capture.Captured != _capture.Offers.len() ||
            _capture.Offers.len() > 256 || _capture.Failures.len() != 0) return null;
        local offers = clone _capture.Offers;
        offers.sort(function( _a, _b ) {
            return _a.ID < _b.ID ? -1 : _a.ID > _b.ID ? 1 : 0;
        });
        local result = "COSET1;seed=" + _seed + ";rev=" + _revision +
            ";count=" + offers.len();
        local previousID = 0;
        foreach (entry in offers)
        {
            if (typeof entry.Wire != "string") return null;
            local parsed = this.decodeOffer(entry.Wire);
            if (parsed == null || parsed.ID <= previousID ||
                parsed.ID != entry.ID || parsed.Hash != entry.Hash ||
                parsed.Type != entry.Type || entry.Bytes != entry.Wire.len())
                return null;
            previousID = parsed.ID;
            result += ";len=" + entry.Wire.len() + ":" + entry.Wire;
            if (result.len() > 16000) return null;
        }
        return result;
    },

    function decodeAll( _text, _expectedSeed )
    {
        if (typeof _expectedSeed == "integer") _expectedSeed = "" + _expectedSeed;
        if (typeof _text != "string" || _text.len() > 16000 ||
            !this.validU64(_expectedSeed) ||
            _text.slice(0, 7) != "COSET1;") return null;
        local seedEnd = _text.find(";", 7);
        if (seedEnd == null || _text.slice(7, 12) != "seed=") return null;
        local seed = _text.slice(12, seedEnd);
        local revStart = seedEnd + 1;
        local revEnd = _text.find(";", revStart);
        if (revEnd == null || _text.slice(revStart, revStart + 4) != "rev=") return null;
        local revision = _text.slice(revStart + 4, revEnd);
        local countStart = revEnd + 1;
        if (_text.slice(countStart, countStart + 6) != "count=") return null;
        local countEnd = _text.find(";", countStart);
        local countText = countEnd == null ? _text.slice(countStart + 6) :
            _text.slice(countStart + 6, countEnd);
        local count = this.parseNumber(countText, "256");
        if (!this.validU64(seed) || seed != _expectedSeed ||
            !this.validU64(revision) || revision == "0" ||
            count == null || (count == 0 && countEnd != null) ||
            (count > 0 && countEnd == null)) return null;
        local offers = [];
        local cursor = countEnd == null ? _text.len() : countEnd + 1;
        local previousID = 0;
        for (local i = 0; i < count; i = ++i)
        {
            if (_text.slice(cursor, cursor + 4) != "len=") return null;
            local colon = _text.find(":", cursor + 4);
            if (colon == null) return null;
            local length = this.parseNumber(_text.slice(cursor + 4, colon), "16000");
            if (length == null || length == 0 || colon + 1 + length > _text.len())
                return null;
            local wire = _text.slice(colon + 1, colon + 1 + length);
            local offer = this.decodeOffer(wire);
            if (offer == null || offer.ID <= previousID) return null;
            previousID = offer.ID;
            offers.push({ ID = offer.ID, Type = offer.Type, Hash = offer.Hash,
                          Bytes = length, Wire = wire, Parsed = offer });
            cursor = colon + 1 + length;
            if (i + 1 < count)
            {
                if (cursor >= _text.len() || _text[cursor] != 59) return null;
                cursor = cursor + 1;
            }
        }
        if (cursor != _text.len()) return null;
        return { Seed = seed, Revision = revision, Count = count,
                 Offers = offers, Text = _text };
    },

    function acceptAll( _text, _expectedSeed )
    {
        local decoded = this.decodeAll(_text, _expectedSeed);
        if (decoded == null) return null;
        local order = this.compareDecimal(decoded.Revision, this.LastSetRevision);
        if (order < 0 || (order == 0 && _text != this.LastSetText)) return null;
        if (order > 0)
        {
            this.LastSetRevision = decoded.Revision;
            this.LastSetText = _text;
        }
        return decoded;
    }
};
