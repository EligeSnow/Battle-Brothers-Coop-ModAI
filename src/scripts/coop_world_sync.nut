// Exact-build 1.5.0.15 world-map view of a second company.
// Created by world_state only after its local player party and map exist.
// The native session supplies validated, ordered W1 snapshots. This script
// never changes the local player, roster, Assets, world time, or vision.
this.coop_world_sync <- {
    m = {
        LocalId = null,
        RemoteId = null,
        ExpectedSeed = null,
        LastSequence = "0",
        LastTick = "0",
        LastSnapshotText = null,
        RemoteEntity = null
    },

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
        {
            if (_value[i] < 48 || _value[i] > 57) return false;
        }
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

    function parseTileCoordinate( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 7) return null;
        local negative = _value[0] == 45;
        local start = negative ? 1 : 0;
        if (start == _value.len() || (_value.len() - start > 1 && _value[start] == 48)) return null;
        local number = 0;
        for (local i = start; i < _value.len(); i = ++i)
        {
            local digit = _value[i] - 48;
            if (digit < 0 || digit > 9) return null;
            number = number * 10 + digit;
            if (number >= 1000000) return null;
        }
        if (negative && number == 0) return null;
        return negative ? -number : number;
    },

    function parsePair( _value )
    {
        local comma = _value.find(",");
        if (comma == null || _value.slice(comma + 1).find(",") != null) return null;
        local x = this.parseTileCoordinate(_value.slice(0, comma));
        local y = this.parseTileCoordinate(_value.slice(comma + 1));
        if (x == null || y == null) return null;
        return { X = x, Y = y };
    },

    function configure( _localId, _expectedSeed )
    {
        if (_localId != "party_A" && _localId != "party_B") return false;
        if (typeof _expectedSeed == "integer") _expectedSeed = "" + _expectedSeed;
        if (!this.validU64(_expectedSeed)) return false;
        if (this.m.LocalId != null)
        {
            return this.m.LocalId == _localId && this.m.ExpectedSeed == _expectedSeed;
        }
        this.m.LocalId = _localId;
        this.m.RemoteId = _localId == "party_A" ? "party_B" : "party_A";
        this.m.ExpectedSeed = _expectedSeed;
        return true;
    },

    function getRemoteEntity()
    {
        return this.m.RemoteEntity;
    },

    function acceptSnapshotText( _text )
    {
        if (this.m.LocalId == null || typeof _text != "string" || _text.len() > 160) return false;
        // W1;seq=N;seed=S;A=x,y;B=x,y;tick=T. No optional fields.
        local fields = [];
        local begin = 0;
        for (local i = 0; i < _text.len(); i = ++i)
        {
            if (_text[i] == 59)
            {
                fields.push(_text.slice(begin, i));
                begin = i + 1;
            }
        }
        fields.push(_text.slice(begin));
        if (fields.len() != 6 || fields[0] != "W1" ||
            fields[1].len() < 5 || fields[2].len() < 6 ||
            fields[3].len() < 4 || fields[4].len() < 4 ||
            fields[5].len() < 6 ||
            fields[1].slice(0, 4) != "seq=" ||
            fields[2].slice(0, 5) != "seed=" ||
            fields[3].slice(0, 2) != "A=" ||
            fields[4].slice(0, 2) != "B=" ||
            fields[5].slice(0, 5) != "tick=") return false;

        local sequence = fields[1].slice(4);
        local seed = fields[2].slice(5);
        local tick = fields[5].slice(5);
        if (!this.validU64(sequence) || sequence == "0" ||
            !this.validU64(seed) || seed != this.m.ExpectedSeed ||
            !this.validU64(tick) || this.compareDecimal(tick, this.m.LastTick) < 0) return false;
        local order = this.compareDecimal(sequence, this.m.LastSequence);
        if (order == 0) return _text == this.m.LastSnapshotText;
        if (order < 0) return false;

        local a = this.parsePair(fields[3].slice(2));
        local b = this.parsePair(fields[4].slice(2));
        if (a == null || b == null || this.World.State == null ||
            this.World.State.getPlayer() == null) return false;
        if (!this.World.isValidTile(a.X, a.Y) || !this.World.isValidTile(b.X, b.Y)) return false;
        local remoteCoords = this.m.RemoteId == "party_A" ? a : b;
        local tile = this.World.getTile(remoteCoords.X, remoteCoords.Y);

        local remote = this.m.RemoteEntity;
        if (remote != null && !remote.isAlive()) remote = null;
        local spawned = false;
        if (remote == null)
        {
            remote = this.World.spawnEntity("scripts/coop_remote_party",
                                            remoteCoords.X, remoteCoords.Y);
            if (remote == null) return false;
            spawned = true;
            if (!remote.bindRemoteCompany(this.m.RemoteId, this.m.LocalId))
            {
                remote.die();
                return false;
            }
        }
        if (!remote.applyRemotePosition(this.m.RemoteId, sequence, tile.Pos.X, tile.Pos.Y))
        {
            if (spawned) remote.die();
            return false;
        }
        this.m.RemoteEntity = remote;
        this.m.LastSequence = sequence;
        this.m.LastTick = tick;
        this.m.LastSnapshotText = _text;
        return true;
    },

    function detachBeforeSave()
    {
        // The caller must invoke this before World.save and abort save if false.
        local remote = this.m.RemoteEntity;
        if (remote == null || !remote.isAlive())
        {
            this.m.RemoteEntity = null;
            return true;
        }
        try
        {
            remote.die();
            if (remote.isAlive()) return false;
        }
        catch (e)
        {
            this.logError("COOP_REMOTE_DETACH_FAILED " + e);
            return false;
        }
        this.m.RemoteEntity = null;
        return true;
    }
};
