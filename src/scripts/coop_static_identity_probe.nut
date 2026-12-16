// Read-only witness for initial settlement/location identities. These
// signatures are diagnostic and are not sufficient to bind a mutable entity.
this.coop_static_identity_probe <- {
    LastError = null,

    function fail( _reason )
    {
        this.LastError = _reason;
        return null;
    },

    function hex( _text )
    {
        if (typeof _text != "string" || _text.len() > 128) return null;
        local digits = "0123456789ABCDEF";
        local result = "";
        for (local i = 0; i < _text.len(); i = ++i)
        {
            local b = _text[i] & 255;
            result += digits.slice(b >> 4, (b >> 4) + 1);
            result += digits.slice(b & 15, (b & 15) + 1);
        }
        return result;
    },

    function addKind( _kind, _entities, _records, _ids, _signatures )
    {
        if (typeof _entities != "array" || _entities.len() > 10000)
            throw "invalid-entities";
        foreach (entity in _entities)
        {
            if (entity == null || !entity.isAlive()) continue;
            local id = entity.getID();
            local faction = entity.getFaction();
            local tile = entity.getTile();
            local typeHex = this.hex(entity.getTypeID());
            local nameHex = this.hex(entity.getName());
            if (typeof id != "integer" || id <= 0 || id > 1000000000 ||
                typeof faction != "integer" || faction < 0 || faction > 65535 ||
                tile == null || typeof tile.Coords.X != "integer" ||
                typeof tile.Coords.Y != "integer" ||
                tile.Coords.X < -999999 || tile.Coords.X > 999999 ||
                tile.Coords.Y < -999999 || tile.Coords.Y > 999999 ||
                typeHex == null || nameHex == null)
                throw "invalid-entity";
            local signature = _kind + "," + faction + "," +
                tile.Coords.X + "," + tile.Coords.Y + "," +
                typeHex + "," + nameHex;
            if (id in _ids || signature in _signatures)
                throw "duplicate-id-or-signature";
            _ids[id] <- true;
            _signatures[signature] <- true;
            _records.push({ ID = id, Signature = signature, Kind = _kind });
        }
    },

    function capture( _settlements, _locations )
    {
        this.LastError = null;
        local records = [];
        local ids = {};
        local signatures = {};
        try
        {
            this.addKind("S", _settlements, records, ids, signatures);
            this.addKind("L", _locations, records, ids, signatures);
        }
        catch (e) { return this.fail("capture:" + e); }
        return records;
    },

    // Reporting only: establish that any strict mismatch is confined to the
    // display-name field, without publishing an alternate identity binding.
    function diagnoseNames( _host, _guest )
    {
        if (typeof _host != "array" || typeof _guest != "array" ||
            _host.len() == 0 || _host.len() != _guest.len() || _host.len() > 10000)
            return null;
        local keyOf = function( _record ) {
            if (typeof _record != "table" || !("Signature" in _record) ||
                typeof _record.Signature != "string") return null;
            local s = _record.Signature;
            local commas = 0, cut = 0;
            for (local i = 0; i < s.len(); i = ++i)
                if (s[i] == 44) { commas++; cut = i; }
            return commas == 5 ? s.slice(0, cut) : null;
        };
        local guest = {}, used = {}, names = [];
        foreach (entry in _guest)
        {
            local key = keyOf(entry);
            if (key == null || key in guest) return null;
            guest[key] <- entry;
        }
        foreach (entry in _host)
        {
            local key = keyOf(entry);
            if (key == null || !(key in guest) || key in used) return null;
            used[key] <- true;
            local localEntry = guest[key];
            if (localEntry.Signature != entry.Signature)
                names.push({ HostID = entry.ID, GuestID = localEntry.ID });
        }
        return { Count = _host.len(), Names = names };
    },

    // Prepare a bijection from an authenticated host startup witness and
    // this client's local witness. This only proves equality of the recorded
    // fields; callers must not use it as a complete mutable-entity signature.
    function match( _host, _guest )
    {
        this.LastError = null;
        if (typeof _host != "array" || typeof _guest != "array" ||
            _host.len() == 0 || _host.len() != _guest.len() ||
            _host.len() > 10000)
            return this.fail("match:invalid-count");
        local guestBySignature = {};
        local guestIDs = {};
        foreach (entry in _guest)
        {
            if (typeof entry != "table" || !("ID" in entry) ||
                !("Signature" in entry) ||
                typeof entry.ID != "integer" || entry.ID <= 0 ||
                entry.ID > 1000000000 ||
                typeof entry.Signature != "string" ||
                entry.Signature.len() == 0 || entry.Signature.len() > 600 ||
                entry.Signature in guestBySignature || entry.ID in guestIDs)
                return this.fail("match:invalid-guest");
            guestBySignature[entry.Signature] <- entry.ID;
            guestIDs[entry.ID] <- true;
        }
        local hostIDs = {};
        local forward = {};
        local reverse = {};
        foreach (entry in _host)
        {
            if (typeof entry != "table" || !("ID" in entry) ||
                !("Signature" in entry) ||
                typeof entry.ID != "integer" || entry.ID <= 0 ||
                entry.ID > 1000000000 ||
                typeof entry.Signature != "string" ||
                entry.Signature.len() == 0 || entry.Signature.len() > 600 ||
                entry.ID in hostIDs ||
                !(entry.Signature in guestBySignature))
                return this.fail("match:invalid-host-or-missing-guest");
            hostIDs[entry.ID] <- true;
            local guestID = guestBySignature[entry.Signature];
            if (guestID in reverse)
                return this.fail("match:duplicate-host-signature");
            forward[entry.ID] <- guestID;
            reverse[guestID] <- entry.ID;
        }
        return { HostToGuest = forward, GuestToHost = reverse,
                 Count = _host.len() };
    }
};
