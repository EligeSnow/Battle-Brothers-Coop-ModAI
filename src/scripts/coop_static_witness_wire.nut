// Bounded, read-only exchange of a startup settlement/location witness.
// The shared QA transport authenticates the host. This codec is independent
// of NPC revisions and never changes a live game entity.
this.coop_static_witness_wire <- {
    Prefix = "NPSB1;rev=0;SI1;",
    LastError = null,
    Seed = null,
    Parser = null,
    Pending = null,
    Complete = null,
    PerChunk = 16,
    MaxRecords = 512,
    MaxBytes = 12000,

    function configure( _seed, _parser )
    {
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (_parser == null || !_parser.validU64(_seed)) return false;
        this.Seed = _seed;
        this.Parser = _parser;
        return true;
    },

    function isMessage( _message )
    {
        return typeof _message == "string" &&
            _message.slice(0, this.Prefix.len()) == this.Prefix;
    },

    function fail( _reason )
    {
        this.LastError = _reason;
        this.Pending = null;
        return null;
    },

    function canonicalInt( _text, _min, _max )
    {
        local n = this.Parser.parseInteger(_text, _min, _max);
        return n != null && "" + n == _text ? n : null;
    },

    function validSignature( _sig )
    {
        if (typeof _sig != "string" || _sig.len() < 5 || _sig.len() > 600 ||
            (_sig.slice(0, 2) != "S," && _sig.slice(0, 2) != "L,")) return false;
        for (local i = 2; i < _sig.len(); i = ++i)
        {
            local c = _sig[i];
            if (c != 44 && c != 45 && !(c >= 48 && c <= 57) && !(c >= 65 && c <= 70))
                return false;
        }
        local fields = this.Parser.splitStrict(_sig, 44, 6);
        if (fields == null || fields.len() != 6 ||
            this.canonicalInt(fields[1], 0, 65535) == null ||
            this.canonicalInt(fields[2], -999999, 999999) == null ||
            this.canonicalInt(fields[3], -999999, 999999) == null)
            return false;
        for (local i = 4; i < 6; i = ++i)
        {
            if (fields[i].len() > 256 || fields[i].len() % 2 != 0) return false;
            for (local j = 0; j < fields[i].len(); j = ++j)
            {
                local c = fields[i][j];
                if (!(c >= 48 && c <= 57) && !(c >= 65 && c <= 70)) return false;
            }
        }
        return true;
    },

    function encode( _records )
    {
        this.LastError = null;
        if (this.Parser == null || typeof _records != "array" ||
            _records.len() == 0 || _records.len() > this.MaxRecords)
            return this.fail("encode-count");
        local total = _records.len();
        local seenIDs = {}, seenSigs = {}, frames = [];
        for (local offset = 0; offset < total; offset += this.PerChunk)
        {
            local frame = this.Prefix + this.Seed + ";" + total + ";" + offset;
            for (local i = offset; i < total && i < offset + this.PerChunk; i = ++i)
            {
                local r = _records[i];
                if (typeof r != "table" || !("ID" in r) || !("Signature" in r) ||
                    typeof r.ID != "integer" || r.ID < 1 || r.ID > 1000000000 ||
                    !this.validSignature(r.Signature) || r.ID in seenIDs ||
                    r.Signature in seenSigs) return this.fail("encode-record");
                seenIDs[r.ID] <- true;
                seenSigs[r.Signature] <- true;
                frame += ";" + r.ID + "|" + r.Signature;
            }
            if (frame.len() > this.MaxBytes) return this.fail("encode-frame-size");
            frames.push(frame);
        }
        frames.push(this.Prefix + this.Seed + ";" + total + ";END");
        return frames;
    },

    function accept( _message )
    {
        this.LastError = null;
        if (this.Parser == null || !this.isMessage(_message) ||
            _message.len() > this.MaxBytes || this.Complete != null)
            return this.fail("unexpected-frame");
        local f = this.Parser.splitStrict(_message.slice(this.Prefix.len()), 59, this.PerChunk + 3);
        if (f == null || f.len() < 3 || f[0] != this.Seed)
            return this.fail("seed-or-header");
        local total = this.canonicalInt(f[1], 1, this.MaxRecords);
        if (total == null) return this.fail("count");
        if (f[2] == "END")
        {
            if (f.len() != 3 || this.Pending == null ||
                this.Pending.Total != total || this.Pending.Records.len() != total)
                return this.fail("incomplete-witness");
            this.Complete = this.Pending.Records;
            this.Pending = null;
            return this.Complete;
        }
        local offset = this.canonicalInt(f[2], 0, total - 1);
        if (offset == null || offset % this.PerChunk != 0) return this.fail("offset");
        local expected = total - offset < this.PerChunk ? total - offset : this.PerChunk;
        if (f.len() != expected + 3) return this.fail("frame-length");
        if (this.Pending == null)
        {
            if (offset != 0) return this.fail("missing-first-frame");
            this.Pending = { Total = total, Records = [], IDs = {}, Signatures = {} };
        }
        local p = this.Pending;
        if (p.Total != total || p.Records.len() != offset)
            return this.fail("out-of-order-frame");
        for (local i = 3; i < f.len(); i = ++i)
        {
            local parts = this.Parser.splitStrict(f[i], 124, 2);
            if (parts == null || parts.len() != 2) return this.fail("bad-pair");
            local id = this.canonicalInt(parts[0], 1, 1000000000);
            local sig = parts[1];
            if (id == null || !this.validSignature(sig) || id in p.IDs || sig in p.Signatures)
                return this.fail("duplicate-or-invalid-pair");
            p.IDs[id] <- true;
            p.Signatures[sig] <- true;
            p.Records.push({ ID = id, Signature = sig });
        }
        return null;
    }
};
