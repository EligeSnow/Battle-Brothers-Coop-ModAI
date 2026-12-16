// QA-only starter-kit type projection. No peer-controlled script filenames.
// Inventory durability, ammunition, modifications and skill instance state
// are deliberately not imported by this adapter.
this.coop_tactical_starter_kit <- {
    m = { Paths = null },
    function configure()
    {
        local approved = [
            "weapons/militia_spear", "weapons/woodcutters_axe",
            "weapons/light_crossbow", "weapons/knife",
            "shields/wooden_shield", "ammo/quiver_of_bolts",
            "armor/ragged_surcoat", "armor/padded_surcoat", "armor/gambeson",
            "armor/thick_tunic", "armor/sackcloth",
            "helmets/aketon_cap", "helmets/open_leather_cap",
            "helmets/full_aketon_cap", "helmets/full_leather_cap",
            "helmets/hood", "helmets/headscarf"
        ];
        local known = {};
        foreach (suffix in approved)
        {
            local path = "scripts/items/" + suffix;
            local instance = this.new(path);
            if (instance == null || typeof instance.ClassNameHash != "integer") return false;
            local id = "" + instance.ClassNameHash;
            if (id in known) return false;
            known[id] <- path;
        }
        this.m.Paths = known;
        return true;
    },
    function key( _items )
    {
        if (typeof _items != "array" || _items.len() > 12) return null;
        local out = "";
        foreach (i, entry in _items)
        {
            if (typeof entry != "table" || !("slot" in entry) || !("classHash" in entry) ||
                typeof entry.slot != "integer" || entry.slot < 0 ||
                entry.slot >= this.Const.ItemSlot.COUNT || typeof entry.classHash != "integer")
                return null;
            out += (i == 0 ? "" : ",") + entry.slot + ":" + entry.classHash;
        }
        return out;
    },
    function prepare( _entries )
    {
        if (this.m.Paths == null || this.key(_entries) == null) return null;
        local placement = [];
        foreach (entry in _entries)
        {
            local id = "" + entry.classHash;
            if (!(id in this.m.Paths)) throw "starter-kit-unsupported-class:" + id;
            local item = this.new(this.m.Paths[id]);
            if (item == null || item.ClassNameHash != entry.classHash ||
                (entry.slot != this.Const.ItemSlot.Bag && item.getSlotType() != entry.slot))
                return null;
            placement.push({ slot = entry.slot, instance = item });
        }
        return placement;
    },
    function apply( _actor, _entries )
    {
        if (_actor == null || !_actor.isAlive()) return null;
        local placement = this.prepare(_entries);
        if (placement == null) return null;
        local items = _actor.getItems(), expected = this.key(_entries);
        items.clear();
        foreach (move in placement)
        {
            local ok = move.slot == this.Const.ItemSlot.Bag ?
                items.addToBag(move.instance) : items.equip(move.instance);
            if (!ok) return null;
        }
        local proof = [];
        foreach (item in items.getAllItems())
            proof.push({ slot = item.getCurrentSlotType(), classHash = item.ClassNameHash });
        return this.key(proof) == expected ? expected : null;
    }
};
