// Bounded, read-only set of canonical NPS1 NPC callback payloads. NPSSET1 is
// an envelope only; it never deserializes, spawns or changes world entities.
this.coop_npc_payload_set <- {
    MaxBytes = 16384,
    MaxRecords = 512,
    Payload = null,
    LastError = null,

    function fail( _reason )
    {
        this.LastError = _reason;
        return null;
    },

    // The game's this.new() returns a script instance without publishing it
    // into the root table. Require the exact instance from the caller.
    function configure( _instance )
    {
        this.LastError = null;
        local kind = typeof _instance;
        if (kind != "table" && kind != "instance")
        {
            this.LastError = "configure:invalid-payload";
            return false;
        }
        local valid = false;
        try
        {
            valid = typeof _instance.validU64 == "function" &&
                typeof _instance.parseInteger == "function" &&
                typeof _instance.encode == "function" &&
                typeof _instance.decode == "function";
        }
        catch (e) { valid = false; }
        if (!valid)
        {
            this.LastError = "configure:invalid-payload";
            return false;
        }
        if (this.Payload != null && this.Payload != _instance)
        {
            this.LastError = "configure:already-configured";
            return false;
        }
        this.Payload = _instance;
        return true;
    },

    function payload()
    {
        return this.Payload;
    },

    function findByte( _text, _byte, _start )
    {
        for (local i = _start; i < _text.len(); i = ++i)
            if (_text[i] == _byte) return i;
        return null;
    },

    function validRevisionAndSeed( _payload, _revision, _seed )
    {
        return _payload.validU64(_revision) && _revision != "0" &&
            _payload.validU64(_seed);
    },

    // Input is already encoded NPS1 strings in strictly increasing host ID
    // order. Every payload must carry this exact revision and campaign seed.
    function encode( _wires, _revision, _seed )
    {
        this.LastError = null;
        local model = this.payload();
        if (typeof _revision == "integer") _revision = "" + _revision;
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (model == null) return this.fail("encode:missing-payload");
        if (typeof _wires != "array" ||
            _wires.len() > this.MaxRecords ||
            !this.validRevisionAndSeed(model, _revision, _seed))
            return this.fail("encode:invalid-header");
        local result = "NPSSET1;rev=" + _revision + ";seed=" + _seed +
            ";count=" + _wires.len() + ";";
        if (result.len() > this.MaxBytes) return this.fail("encode:too-large");
        local lastID = 0;
        for (local i = 0; i < _wires.len(); i = ++i)
        {
            local wire = _wires[i];
            if (typeof wire != "string" || wire.len() == 0 ||
                wire.len() > this.MaxBytes)
                return this.fail("encode:invalid-entity-length:index=" + i);
            local state;
            try
            {
                state = model.decode(wire, _seed);
                if (state == null || state.Sequence != _revision ||
                    model.encode(state, _revision, _seed) != wire)
                    return this.fail("encode:invalid-entity:index=" + i);
            }
            catch (e) { return this.fail("encode:entity-exception:index=" + i); }
            if (state.ID <= lastID)
                return this.fail("encode:duplicate-or-unsorted-id:index=" + i);
            lastID = state.ID;
            result += state.ID + "," + wire.len() + ":" + wire;
            if (result.len() > this.MaxBytes) return this.fail("encode:too-large");
        }
        return result;
    },

    function decode( _text, _expectedSeed )
    {
        this.LastError = null;
        local model = this.payload();
        if (typeof _expectedSeed == "integer") _expectedSeed = "" + _expectedSeed;
        if (model == null) return this.fail("decode:missing-payload");
        if (typeof _text != "string" ||
            _text.len() > this.MaxBytes ||
            !model.validU64(_expectedSeed))
            return this.fail("decode:invalid-input");

        local cursor = 0;
        local tokens = [];
        for (local i = 0; i < 4; i = ++i)
        {
            local end = this.findByte(_text, 59, cursor);
            if (end == null) return this.fail("decode:missing-header-field");
            tokens.push(_text.slice(cursor, end));
            cursor = end + 1;
        }
        if (tokens[0] != "NPSSET1" || tokens[1].slice(0, 4) != "rev=" ||
            tokens[2] != "seed=" + _expectedSeed ||
            tokens[3].slice(0, 6) != "count=")
            return this.fail("decode:invalid-header");
        local revision = tokens[1].slice(4);
        local count = model.parseInteger(tokens[3].slice(6), 0, this.MaxRecords);
        if (!this.validRevisionAndSeed(model, revision, _expectedSeed) ||
            count == null)
            return this.fail("decode:invalid-revision-or-count");

        local records = [];
        local lastID = 0;
        for (local i = 0; i < count; i = ++i)
        {
            local comma = this.findByte(_text, 44, cursor);
            if (comma == null || comma - cursor > 10)
                return this.fail("decode:missing-id:index=" + i);
            local colon = this.findByte(_text, 58, comma + 1);
            if (colon == null || colon - comma > 6)
                return this.fail("decode:missing-length:index=" + i);
            local id = model.parseInteger(_text.slice(cursor, comma), 1, 1000000000);
            local length = model.parseInteger(_text.slice(comma + 1, colon),
                1, this.MaxBytes);
            if (id == null || length == null || id <= lastID ||
                colon + 1 + length > _text.len())
                return this.fail("decode:invalid-id-or-length:index=" + i);
            cursor = colon + 1;
            local wire = _text.slice(cursor, cursor + length);
            cursor += length;
            local state;
            try
            {
                state = model.decode(wire, _expectedSeed);
                if (state == null || state.ID != id ||
                    state.Sequence != revision ||
                    model.encode(state, revision, _expectedSeed) != wire)
                    return this.fail("decode:invalid-entity:index=" + i);
            }
            catch (e) { return this.fail("decode:entity-exception:index=" + i); }
            lastID = id;
            records.push({ ID = id, Wire = wire, State = state });
        }
        if (cursor != _text.len()) return this.fail("decode:trailing-data");
        return { Revision = revision, Seed = _expectedSeed, Records = records };
    }
};
