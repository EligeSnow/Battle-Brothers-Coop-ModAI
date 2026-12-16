// Read-only guest cache of host contract offers. It never constructs a
// vanilla contract or changes World.Contracts, faction state, RNG or IDs.
this.coop_contract_mirror <- {
    m = {
        ExpectedSeed = null,
        Stream = null,
        Revision = "0",
        LastText = null,
        OffersByHostId = {},
        Keys = []
    },

    function configure( _seed, _stream )
    {
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (_stream == null || !_stream.validU64(_seed)) return false;
        if (this.m.ExpectedSeed != null)
            return this.m.ExpectedSeed == _seed && this.m.Stream == _stream;
        this.m.ExpectedSeed = _seed;
        this.m.Stream = _stream;
        return true;
    },

    function acceptSet( _text )
    {
        if (this.m.ExpectedSeed == null) return false;
        local parsed = this.m.Stream.decodeAll(_text, this.m.ExpectedSeed);
        if (parsed == null) return false;
        local order = this.m.Stream.compareDecimal(parsed.Revision, this.m.Revision);
        if (order < 0 || (order == 0 && _text != this.m.LastText)) return false;
        if (order == 0) return true;

        // Build a complete replacement before publishing it. The key is a
        // namespace for host offer IDs, never a local vanilla contract ID.
        local replacement = {};
        local keys = [];
        foreach (entry in parsed.Offers)
        {
            local key = "host:" + entry.ID;
            if (key in replacement) return false;
            replacement[key] <- {
                HostID = entry.ID,
                Key = key,
                Type = entry.Type,
                Faction = entry.Parsed.Faction,
                ClassNameHash = entry.Hash,
                Wire = entry.Wire
            };
            keys.push(key);
        }
        this.m.OffersByHostId = replacement;
        this.m.Keys = keys;
        this.m.Revision = parsed.Revision;
        this.m.LastText = _text;
        return true;
    },

    function getCount()
    {
        return this.m.Keys.len();
    },

    function getKeys()
    {
        return clone this.m.Keys;
    },

    function getOffer( _hostID )
    {
        if (typeof _hostID != "integer" || _hostID <= 0) return null;
        local key = "host:" + _hostID;
        if (!(key in this.m.OffersByHostId)) return null;
        local entry = this.m.OffersByHostId[key];
        return {
            HostID = entry.HostID,
            Key = entry.Key,
            Type = entry.Type,
            Faction = entry.Faction,
            ClassNameHash = entry.ClassNameHash,
            Wire = entry.Wire
        };
    },

    function getRevision()
    {
        return this.m.Revision;
    }
};
