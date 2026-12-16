// Host-ID to guest-ID mapping for an eventual authoritative NPC stream.
// This module records identity only. It never spawns, moves or destroys an
// entity and must not be used to bind by numeric ID without a full signature.
this.coop_npc_id_map <- {
    m = {
        Seed = null,
        LastSequence = "0",
        HostToGuest = {},
        GuestToHost = {},
        RetiredHost = {},
        Bootstrapped = false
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

    function validId( _id )
    {
        return typeof _id == "integer" && _id > 0 && _id <= 1000000000;
    },

    function validSignature( _signature )
    {
        return typeof _signature == "string" && _signature.len() > 0 &&
            _signature.len() <= 256;
    },

    function configure( _seed )
    {
        if (typeof _seed == "integer") _seed = "" + _seed;
        if (!this.validU64(_seed)) return false;
        if (this.m.Seed != null) return this.m.Seed == _seed;
        this.m.Seed = _seed;
        return true;
    },

    // Both sides must supply *all* initial NPCs and a verified, complete
    // semantic signature (troops, flags, controller/loot and other state).
    // No partial mapping is published if even one entry conflicts.
    function bootstrap( _sequence, _host, _guest )
    {
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (this.m.Seed == null || this.m.Bootstrapped ||
            !this.validU64(_sequence) || _sequence == "0" ||
            typeof _host != "array" || typeof _guest != "array" ||
            _host.len() != _guest.len() || _host.len() > 512) return false;
        local guestById = {};
        local hostSeen = {};
        local guestSeen = {};
        foreach (entry in _guest)
        {
            if (!("ID" in entry) || !("Signature" in entry) ||
                !this.validId(entry.ID) || !this.validSignature(entry.Signature) ||
                entry.ID in guestSeen)
                return false;
            guestSeen[entry.ID] <- true;
            guestById[entry.ID] <- entry;
        }
        local forward = {};
        local reverse = {};
        foreach (entry in _host)
        {
            if (!("ID" in entry) || !("Signature" in entry) ||
                !this.validId(entry.ID) || !this.validSignature(entry.Signature) ||
                entry.ID in hostSeen)
                return false;
            hostSeen[entry.ID] <- true;
            local guestId = null;
            if (entry.ID in guestById)
            {
                if (guestById[entry.ID].Signature != entry.Signature) return false;
                guestId = entry.ID;
            }
            else
            {
                // Different initial engine IDs may be mapped only when the
                // complete signature has exactly one remaining guest match.
                foreach (guestEntry in _guest)
                {
                    if (guestEntry.Signature == entry.Signature &&
                        !(guestEntry.ID in reverse))
                    {
                        if (guestId != null) return false;
                        guestId = guestEntry.ID;
                    }
                }
                if (guestId == null) return false;
            }
            if (guestId in reverse) return false;
            forward[entry.ID] <- { GuestID = guestId, Signature = entry.Signature };
            reverse[guestId] <- entry.ID;
        }
        this.m.HostToGuest = forward;
        this.m.GuestToHost = reverse;
        this.m.LastSequence = _sequence;
        this.m.Bootstrapped = true;
        return true;
    },

    function resolve( _hostId, _signature )
    {
        if (!this.m.Bootstrapped || !this.validId(_hostId) ||
            !this.validSignature(_signature) || !(_hostId in this.m.HostToGuest))
            return null;
        local binding = this.m.HostToGuest[_hostId];
        return binding.Signature == _signature ? binding.GuestID : null;
    },

    // Call only after a guest entity was created *from this host spawn* and
    // its complete signature matched. The guest ID need not equal host ID.
    function bindSpawn( _sequence, _hostId, _guestId, _hostSignature, _guestSignature )
    {
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (!this.m.Bootstrapped || !this.validU64(_sequence) ||
            this.compareDecimal(_sequence, this.m.LastSequence) <= 0 ||
            !this.validId(_hostId) || !this.validId(_guestId) ||
            !this.validSignature(_hostSignature) ||
            _hostSignature != _guestSignature ||
            _hostId in this.m.HostToGuest || _hostId in this.m.RetiredHost ||
            _guestId in this.m.GuestToHost) return false;
        this.m.HostToGuest[_hostId] <- {
            GuestID = _guestId, Signature = _hostSignature
        };
        this.m.GuestToHost[_guestId] <- _hostId;
        this.m.LastSequence = _sequence;
        return true;
    },

    // Retire only a known pair. The host ID cannot be rebound later in the
    // same campaign, even if a different guest entity reuses its local ID.
    function retire( _sequence, _hostId, _guestId )
    {
        if (typeof _sequence == "integer") _sequence = "" + _sequence;
        if (!this.m.Bootstrapped || !this.validU64(_sequence) ||
            this.compareDecimal(_sequence, this.m.LastSequence) <= 0 ||
            !this.validId(_hostId) || !this.validId(_guestId) ||
            !(_hostId in this.m.HostToGuest) ||
            this.m.HostToGuest[_hostId].GuestID != _guestId) return false;
        delete this.m.HostToGuest[_hostId];
        delete this.m.GuestToHost[_guestId];
        this.m.RetiredHost[_hostId] <- true;
        this.m.LastSequence = _sequence;
        return true;
    }
};
