// Bounded per-entity NPC callback stream. All records of one logical revision
// become visible together only after a validated NPSB1 barrier. No world calls.
this.coop_npc_entity_stream <- {
    MaxMessageBytes = 16384,
    MaxRevisionBytes = 1048576,
    MaxRecords = 512,
    Payload = null,
    Seed = null,
    LastRevision = "0",
    Pending = null,
    Latest = null,
    LastError = null,

    function fail( _reason )
    {
        this.LastError = _reason;
        return null;
    },

    function reject( _reason )
    {
        this.Pending = null;
        return this.fail(_reason);
    },

    function compareDecimal( _left, _right )
    {
        if (_left.len() != _right.len())
            return _left.len() < _right.len() ? -1 : 1;
        for (local i = 0; i < _left.len(); i = ++i)
        {
            if (_left[i] < _right[i]) return -1;
            if (_left[i] > _right[i]) return 1;
        }
        return 0;
    },

    function configure( _payload, _seed )
    {
        this.LastError = null;
        if (typeof _seed == "integer") _seed = "" + _seed;
        local kind = typeof _payload;
        if ((kind != "table" && kind != "instance") ||
            typeof _seed != "string")
            return this.fail("configure:invalid-input") == true;
        local valid = false;
        try
        {
            valid = typeof _payload.validU64 == "function" &&
                typeof _payload.parseInteger == "function" &&
                typeof _payload.encode == "function" &&
                typeof _payload.decode == "function" &&
                _payload.validU64(_seed);
        }
        catch (e) { valid = false; }
        if (!valid) return this.fail("configure:invalid-payload-or-seed") == true;
        if (this.Payload != null)
        {
            if (this.Payload == _payload && this.Seed == _seed) return true;
            return this.fail("configure:already-configured") == true;
        }
        this.Payload = _payload;
        this.Seed = _seed;
        return true;
    },

    function findByte( _text, _byte, _start )
    {
        for (local i = _start; i < _text.len(); i = ++i)
            if (_text[i] == _byte) return i;
        return null;
    },

    function header( _text, _tokens )
    {
        local cursor = 0;
        local fields = [];
        for (local i = 0; i < _tokens; i = ++i)
        {
            local end = this.findByte(_text, 59, cursor);
            if (end == null) return null;
            fields.push(_text.slice(cursor, end));
            cursor = end + 1;
        }
        return { Fields = fields, Position = cursor };
    },

    function encodeRevision( _wires, _revision )
    {
        this.LastError = null;
        if (typeof _revision == "integer") _revision = "" + _revision;
        if (this.Payload == null || this.Seed == null ||
            typeof _wires != "array" || _wires.len() > this.MaxRecords ||
            !this.Payload.validU64(_revision) || _revision == "0")
            return this.fail("encode:invalid-input");
        local messages = [];
        local ids = [];
        local previousID = 0;
        local bytes = 0;
        for (local i = 0; i < _wires.len(); i = ++i)
        {
            local wire = _wires[i];
            if (typeof wire != "string" || wire.len() == 0)
                return this.fail("encode:invalid-entity:index=" + i);
            local state;
            try
            {
                state = this.Payload.decode(wire, this.Seed);
                if (state == null || state.Sequence != _revision ||
                    this.Payload.encode(state, _revision, this.Seed) != wire)
                    return this.fail("encode:invalid-entity:index=" + i);
            }
            catch (e) { return this.fail("encode:entity-exception:index=" + i); }
            if (state.ID <= previousID)
                return this.fail("encode:duplicate-or-unsorted-id:index=" + i);
            previousID = state.ID;
            ids.push(state.ID);
            local message = "NPSE1;rev=" + _revision + ";seed=" + this.Seed +
                ";index=" + i + ";count=" + _wires.len() +
                ";id=" + state.ID + ";len=" + wire.len() + ";" + wire;
            if (message.len() > this.MaxMessageBytes)
                return this.fail("encode:message-over-16k:index=" + i);
            bytes += message.len();
            if (bytes > this.MaxRevisionBytes)
                return this.fail("encode:revision-over-1m");
            messages.push(message);
        }
        local barrier = "NPSB1;rev=" + _revision + ";seed=" + this.Seed +
            ";count=" + ids.len() + ";ids=";
        foreach (index, id in ids)
            barrier += (index == 0 ? "" : ",") + id;
        if (barrier.len() > this.MaxMessageBytes ||
            bytes + barrier.len() > this.MaxRevisionBytes)
            return this.fail("encode:barrier-over-limit");
        messages.push(barrier);
        return { Revision = _revision, Count = ids.len(),
                 TotalBytes = bytes + barrier.len(), Messages = messages };
    },

    // A sequenced control record, not an empty world snapshot.
    // Reuse the versioned barrier prefix on the existing authenticated channel.
    function encodeRetire( _revision, _id, _kind )
    {
        if (typeof _revision == "integer") _revision = "" + _revision;
        if (this.Payload == null || !this.Payload.validU64(_revision) ||
            _revision == "0" || typeof _id != "integer" || _id < 1 ||
            _id > 1000000000 || (_kind != "gone" && _kind != "qa-visual"))
            return null;
        return "NPSB1;rev=" + _revision + ";seed=" + this.Seed +
            ";retire=" + _id + ";kind=" + _kind;
    },

    function acceptRetire( _message, _header )
    {
        local revision = _header.Fields[1].slice(4);
        local id = this.Payload.parseInteger(_header.Fields[3].slice(7), 1, 1000000000);
        local k = _message.slice(_header.Position);
        if (_header.Fields[1].slice(0, 4) != "rev=" || id == null ||
            !this.Payload.validU64(revision) || this.compareDecimal(revision, this.LastRevision) <= 0 ||
            this.Latest == null || this.Pending != null || k.slice(0, 5) != "kind=")
            return this.fail("retire:invalid-metadata-or-order");
        local kind = k.slice(5);
        if (this.encodeRetire(revision, id, kind) != _message)
            return this.fail("retire:invalid-canonical-record");
        this.LastRevision = revision;
        return { Revision = revision, Seed = this.Seed, RetireID = id, RetireKind = kind };
    },

    function accept( _message )
    {
        this.LastError = null;
        if (this.Payload == null || this.Seed == null ||
            typeof _message != "string" || _message.len() == 0 ||
            _message.len() > this.MaxMessageBytes)
            return this.reject("accept:invalid-input");
        if (_message.slice(0, 6) == "NPSE1;")
        {
            local h = this.header(_message, 7);
            if (h == null || h.Fields[0] != "NPSE1" ||
                h.Fields[1].slice(0, 4) != "rev=" ||
                h.Fields[2] != "seed=" + this.Seed ||
                h.Fields[3].slice(0, 6) != "index=" ||
                h.Fields[4].slice(0, 6) != "count=" ||
                h.Fields[5].slice(0, 3) != "id=" ||
                h.Fields[6].slice(0, 4) != "len=")
                return this.reject("accept:invalid-entity-header");
            local revision = h.Fields[1].slice(4);
            local index = this.Payload.parseInteger(h.Fields[3].slice(6), 0,
                this.MaxRecords - 1);
            local count = this.Payload.parseInteger(h.Fields[4].slice(6), 1,
                this.MaxRecords);
            local id = this.Payload.parseInteger(h.Fields[5].slice(3), 1,
                1000000000);
            local length = this.Payload.parseInteger(h.Fields[6].slice(4), 1,
                this.MaxMessageBytes);
            if (!this.Payload.validU64(revision) || revision == "0" ||
                this.compareDecimal(revision, this.LastRevision) <= 0 ||
                index == null || count == null || id == null ||
                length == null || index >= count ||
                h.Position + length != _message.len())
                return this.reject("accept:invalid-entity-metadata");
            local wire = _message.slice(h.Position);
            local state;
            try
            {
                state = this.Payload.decode(wire, this.Seed);
                if (state == null || state.Sequence != revision ||
                    state.ID != id ||
                    this.Payload.encode(state, revision, this.Seed) != wire)
                    return this.reject("accept:invalid-entity-payload");
            }
            catch (e) { return this.reject("accept:entity-exception"); }
            if (this.Pending == null ||
                this.compareDecimal(revision, this.Pending.Revision) > 0)
            {
                if (index != 0) return this.reject("accept:missing-first-entity");
                this.Pending = { Revision = revision, Count = count,
                                 IDs = [], Wires = [], States = [], Bytes = 0 };
            }
            if (this.Pending.Revision != revision ||
                this.Pending.Count != count ||
                index != this.Pending.Wires.len() ||
                (this.Pending.IDs.len() != 0 &&
                 id <= this.Pending.IDs[this.Pending.IDs.len() - 1]))
                return this.reject("accept:out-of-order-or-duplicate");
            this.Pending.Bytes += _message.len();
            if (this.Pending.Bytes > this.MaxRevisionBytes)
                return this.reject("accept:revision-over-1m");
            this.Pending.IDs.push(id);
            this.Pending.Wires.push(wire);
            this.Pending.States.push(state);
            return null;
        }
        if (_message.slice(0, 6) != "NPSB1;")
            return this.reject("accept:unknown-message");
        local h = this.header(_message, 4);
        if (h != null && h.Fields[3].slice(0, 7) == "retire=")
            return this.acceptRetire(_message, h);
        if (h == null || h.Fields[0] != "NPSB1" ||
            h.Fields[1].slice(0, 4) != "rev=" ||
            h.Fields[2] != "seed=" + this.Seed ||
            h.Fields[3].slice(0, 6) != "count=" ||
            _message.slice(h.Position, h.Position + 4) != "ids=")
            return this.reject("accept:invalid-barrier-header");
        local revision = h.Fields[1].slice(4);
        local count = this.Payload.parseInteger(h.Fields[3].slice(6), 0,
            this.MaxRecords);
        if (!this.Payload.validU64(revision) || revision == "0" ||
            this.compareDecimal(revision, this.LastRevision) <= 0 ||
            count == null)
            return this.reject("accept:invalid-barrier-metadata");
        local idText = _message.slice(h.Position + 4);
        local listed = [];
        if (idText.len() != 0)
        {
            local cursor = 0;
            while (cursor <= idText.len())
            {
                local comma = this.findByte(idText, 44, cursor);
                local end = comma == null ? idText.len() : comma;
                local id = this.Payload.parseInteger(idText.slice(cursor, end),
                    1, 1000000000);
                if (id == null || listed.len() >= this.MaxRecords ||
                    (listed.len() != 0 && id <= listed[listed.len() - 1]))
                    return this.reject("accept:invalid-barrier-ids");
                listed.push(id);
                if (comma == null) break;
                cursor = comma + 1;
            }
        }
        if (listed.len() != count)
            return this.reject("accept:barrier-count-mismatch");
        if (count == 0 && this.Pending == null)
            this.Pending = { Revision = revision, Count = 0,
                             IDs = [], Wires = [], States = [], Bytes = 0 };
        if (this.Pending == null || this.Pending.Revision != revision ||
            this.Pending.Count != count || this.Pending.IDs.len() != count ||
            this.Pending.Bytes + _message.len() > this.MaxRevisionBytes)
            return this.reject("accept:incomplete-revision");
        for (local i = 0; i < count; i = ++i)
            if (listed[i] != this.Pending.IDs[i])
                return this.reject("accept:barrier-id-mismatch");
        local complete = { Revision = revision, Seed = this.Seed,
            Count = count, IDs = this.Pending.IDs,
            Wires = this.Pending.Wires, States = this.Pending.States,
            TotalBytes = this.Pending.Bytes + _message.len() };
        this.Latest = complete;
        this.LastRevision = revision;
        this.Pending = null;
        return complete;
    }
};
