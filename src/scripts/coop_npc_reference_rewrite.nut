// Pure 1.5.0.15 party callback reference rewrite. Input Fields must come from
// a validated NPS1. This never calls onDeserialize or touches the game world.
this.coop_npc_reference_rewrite <- {
    LastError = null,

    // Schema-only audit for a real host payload. The temporary identity table
    // is never exposed or used as an actual host-to-guest binding.
    function inspect( _state, _orderKinds )
    {
        this.LastError = null;
        if (_state == null || typeof _state.Fields != "array" ||
            typeof _orderKinds != "table")
        {
            this.LastError = "inspect:invalid-input";
            return null;
        }
        local temporary = {};
        foreach (entry in _state.Fields)
        {
            if (entry.Type == 5 && typeof entry.Value == "integer" &&
                entry.Value > 0 && entry.Value <= 1000000000)
                temporary["" + entry.Value] <- entry.Value;
        }
        local result = this.rewrite(_state, _orderKinds, temporary);
        if (result == null) return null;
        local references = [];
        foreach (ref in result.References)
            references.push({ Index = ref.Index, Kind = ref.Kind,
                              HostID = ref.HostID });
        return { HostID = result.HostID, References = references };
    },

    function rewrite( _state, _orderKinds, _entityIDs )
    {
        this.LastError = null;
        if (_state == null || typeof _state.Fields != "array" ||
            _state.Fields.len() > 4096 || typeof _orderKinds != "table" ||
            typeof _entityIDs != "table")
        {
            this.LastError = "invalid-input";
            return null;
        }
        local source = _state.Fields;
        local fields = [];
        foreach (entry in source)
            fields.push({ Type = entry.Type, Value = entry.Value });
        local cursor = 0;
        local refs = [];
        local take = function( _type ) {
            if (cursor >= source.len() || source[cursor].Type != _type)
                throw "type-or-end:index=" + cursor + ":expected=" + _type;
            local value = source[cursor].Value;
            local kind = typeof value;
            if ((_type == 8 && kind != "bool") ||
                (_type == 9 && kind != "string") ||
                (_type == 7 && kind != "float" && kind != "integer") ||
                (_type != 7 && _type != 8 && _type != 9 && kind != "integer"))
                throw "value-kind:index=" + cursor;
            if ((_type == 1 && (value < 0 || value > 255)) ||
                (_type == 2 && (value < -128 || value > 127)) ||
                (_type == 3 && (value < 0 || value > 65535)) ||
                (_type == 4 && (value < -32768 || value > 32767)) ||
                (_type == 9 && value.len() > 4096))
                throw "value-range:index=" + cursor;
            cursor = cursor + 1;
            return value;
        };
        local reference = function( _kind ) {
            local at = cursor;
            local hostID = take(5);
            if (hostID == 0) return;
            if (hostID < 0 || hostID > 1000000000)
                throw "invalid-host-id:index=" + at;
            local key = "" + hostID;
            if (!_entityIDs.rawin(key))
                throw "unmapped-host-id:index=" + at + ":id=" + hostID;
            local guestID = _entityIDs[key];
            if (typeof guestID != "integer" || guestID <= 0 ||
                guestID > 1000000000)
                throw "invalid-guest-id:index=" + at;
            fields[at].Value = guestID;
            refs.push({ Index = at, Kind = _kind,
                        HostID = hostID, GuestID = guestID });
        };
        local order = function( _kind ) {
            // Every vanilla order starts with world_behavior.IsEnabled.
            take(8);
            if (_kind == "ambush") take(7);
            else if (_kind == "attack_zone" || _kind == "swim")
            {
                take(4); take(4);
            }
            else if (_kind == "conquer" || _kind == "raid")
            {
                take(4); take(4);
                if (_kind == "conquer") take(8);
                take(7); take(7);
            }
            else if (_kind == "convert" || _kind == "destroy")
            {
                take(4); take(4); reference(_kind + "-target");
                take(8); take(7); take(7);
            }
            else if (_kind == "despawn" || _kind == "unload") {}
            else if (_kind == "guard")
            {
                take(4); take(4); take(7); take(7);
            }
            else if (_kind == "intercept" || _kind == "mercenary")
                reference(_kind + "-target");
            else if (_kind == "move" || _kind == "patrol")
            {
                take(4); take(4); take(8); take(8);
                if (_kind == "patrol") take(7);
            }
            else if (_kind == "occupy")
            {
                reference("occupy-target"); take(8); take(7); take(7);
            }
            else if (_kind == "roam")
            {
                // Const.World.TerrainType.COUNT == 19 in config/world.nut.
                for (local i = 0; i < 19; i = ++i) take(8);
                reference("roam-pivot");
                take(1); take(1); take(7); take(7); take(8);
            }
            else if (_kind == "sleep" || _kind == "wait")
            {
                take(7); take(7);
            }
            else throw "unsupported-order-kind:" + _kind;
        };
        try
        {
            // world_entity.onSerialize: name, description, troops, combat,
            // inventory, flags, and a final compatibility Bool.
            take(9); take(9);
            local troops = take(1);
            for (local i = 0; i < troops; i = ++i)
            {
                take(3); take(1); take(7); take(2); take(9); take(6);
            }
            take(6); take(6); take(7); take(7);
            local inventory = take(1);
            for (local i = 0; i < inventory; i = ++i) take(9);
            take(7);
            for (local i = 0; i < 6; i = ++i) take(8);
            local tags = take(3);
            for (local i = 0; i < tags; i = ++i)
            {
                take(9);
                local tagType = take(1);
                if (tagType == 0) take(6);
                else if (tagType == 1) take(7);
                else if (tagType == 2) take(8);
                else if (tagType == 3) take(9);
                else throw "invalid-tag-type:index=" + cursor;
            }
            take(8);

            // party.onSerialize and the exact fixed world_controller behaviors:
            // idle Bool; attack Bool,U32,F32; flee Bool,F32.
            for (local i = 0; i < 5; i = ++i) take(7);
            take(1); take(7); take(3);
            local hasController = take(6);
            if (hasController != 0 && hasController != 1)
                throw "invalid-controller-marker";
            if (hasController == 1)
            {
                local opponents = take(3);
                for (local i = 0; i < opponents; i = ++i)
                {
                    reference("known-opponent");
                    take(7); take(7); take(6);
                }
                take(8); take(8);
                reference("attack-target");
                take(7); take(8); take(7);
                local orders = take(1);
                for (local i = 0; i < orders; i = ++i)
                {
                    local hash = take(6);
                    local key = "" + hash;
                    if (!_orderKinds.rawin(key))
                        throw "unknown-order-hash:" + hash;
                    order(_orderKinds[key]);
                }
            }
            for (local i = 0; i < 4; i = ++i) take(3);
            for (local i = 0; i < 5; i = ++i) take(8);
            take(7); take(1);
            if (cursor != source.len()) throw "trailing-fields:index=" + cursor;
        }
        catch (e)
        {
            this.LastError = "rewrite:" + e;
            return null;
        }
        return { HostID = _state.ID, Fields = fields, References = refs };
    }
};
