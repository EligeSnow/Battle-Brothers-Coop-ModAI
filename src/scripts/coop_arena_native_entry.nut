// Arena eligibility from live native actors, not peer-supplied item flags.
// The caller must supply pre-agreed owned slots, not arbitrary selections.
this.coop_arena_native_entry <- {
    function check( _format, _rows, _const )
    {
        if (_format != "standard" && _format != "tournament") return { Why="format", Slots=null };
        if (typeof _rows != "array" || _rows.len() == 0) return { Why="empty", Slots=null };
        if (_rows.len() > (_format == "standard" ? 3 : 5)) return { Why="capacity", Slots=null };
        local roster = {}, nativeIds = {}, slots = [];
        foreach (row in _rows)
        {
            if (row == null || (row.Company != "party_A" && row.Company != "party_B") ||
                typeof row.Slot != "integer" || row.Slot < 1 || row.Slot > 64 ||
                row.Actor == null || !row.Actor.isAlive()) return { Why="fighter", Slots=null };
            local actor = row.Actor, id = actor.getID(), identity = row.Company + ":" + row.Slot;
            if (id in nativeIds || identity in roster) return { Why="duplicate", Slots=null };
            local collar = actor.getItems().getItemAtSlot(_const.ItemSlot.Accessory);
            if (collar == null || collar.getID() != "accessory.arena_collar")
                return { Why="collar", Slots=null };
            roster[identity] <- true;
            nativeIds[id] <- true;
            slots.push(identity);
        }
        slots.sort();
        return { Why="admitted", Slots=slots };
    }
};
