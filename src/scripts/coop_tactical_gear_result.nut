// Read and apply one fixture's gear state without changing the owner, item
// class, slot, upgrades, capacity or inventory layout.
this.coop_tactical_gear_result <- {
    function items( _actor, _codec )
    {
        local entries = [];
        foreach (item in _actor.getItems().getAllItems())
        {
            local state = _codec.capture(item);
            if (state == null) return null;
            state.slot <- item.getCurrentSlotType();
            state.classHash <- item.ClassNameHash;
            entries.push({ actorItem = item, state = state });
        }
        return entries;
    },
    function key( _entries )
    {
        local out = "";
        foreach (entry in _entries)
        {
            local e = entry.state;
            out += (out == "" ? "" : ",") + e.slot + ":" + e.classHash +
                ":" + e.condition + ":" + e.conditionMax + ":" + e.ammo + ":" + e.ammoMax;
        }
        return out;
    },
    function capture( _rows )
    {
        local codec = this.new("scripts/coop_tactical_kit_state");
        local roles = { party_A = [], party_B = [] }, proof = "";
        foreach (row in _rows)
        {
            if (!(row.Company in roles) || row.Slot != roles[row.Company].len() + 1 ||
                !row.Actor.isAlive()) return null;
            local entries = this.items(row.Actor,codec);
            if (entries == null) return null;
            local clean = [];
            foreach (record in entries) clean.push({ state = record.state });
            roles[row.Company].push({ id = row.WorldActorId, items = clean });
            proof += ";" + row.Company + ":" + row.Slot + "|" + this.key(clean);
        }
        return roles.party_A.len() == 3 && roles.party_B.len() == 3 ?
            { roles=roles, proof=proof } : null;
    },
    function prepareOwn( _settled, _role, _worldRoster )
    {
        if (_settled == null || !(_role in _settled.roles) || _worldRoster == null)
            return null;
        local codec = this.new("scripts/coop_tactical_kit_state");
        local actors = _worldRoster.getAll(), approved = _settled.roles[_role];
        if (actors.len() != 3 || actors.len() != approved.len()) return null;
        local changes = [], signatures = [], bodyLoss = 0;
        for (local i = 0; i < actors.len(); i = ++i)
        {
            local actor = actors[i], replacement = approved[i];
            if (actor == null || !actor.isAlive() || actor.getID() != replacement.id) return null;
            local items = this.items(actor,codec);
            if (items == null || items.len() != replacement.items.len()) return null;
            for (local j = 0; j < items.len(); j = ++j)
            {
                local before = items[j].state, after = replacement.items[j].state;
                if (before.slot != after.slot || before.classHash != after.classHash ||
                    before.conditionMax != after.conditionMax || before.ammoMax != after.ammoMax ||
                    !codec.valid(after) || after.condition > before.condition || after.ammo > before.ammo)
                    return null;
                if (before.slot == this.Const.ItemSlot.Body || before.slot == this.Const.ItemSlot.Head)
                    bodyLoss += before.condition - after.condition;
                if (before.condition != after.condition || before.ammo != after.ammo)
                    changes.push({ object=items[j].actorItem, before=before, after=after });
            }
            signatures.push(this.key(replacement.items));
        }
        return { codec=codec, edits=changes, signatures=signatures, bodyLoss=bodyLoss };
    },
    function apply( _tx )
    {
        for (local i = 0; i < _tx.edits.len(); i = ++i)
        {
            local edit = _tx.edits[i];
            if (!_tx.codec.copy(edit.object,edit.after))
            {
                for (local j = 0; j <= i; j = ++j)
                    _tx.codec.copy(_tx.edits[j].object,_tx.edits[j].before);
                return false;
            }
        }
        return true;
    },
    function rollback( _tx )
    {
        foreach (edit in _tx.edits) _tx.codec.copy(edit.object,edit.before);
    }
};
