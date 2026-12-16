// RM2 vetted item state: condition in hundredths and real ammunition count.
// We don't instantiate arbitrary classes, or import runes, upgrades or lore.
this.coop_tactical_kit_state <- {
    function valid( _r )
    {
        if (typeof _r != "table") return false;
        foreach (key in ["condition", "conditionMax", "ammo", "ammoMax"])
            if (!(key in _r) || typeof _r[key] != "integer") return false;
        local cond = _r.condition >= 0 && _r.condition <= _r.conditionMax &&
            _r.conditionMax <= 300000;
        return cond && ((_r.ammo == -1 && _r.ammoMax == -1) ||
            (_r.ammo >= 0 && _r.ammo <= _r.ammoMax && _r.ammoMax <= 100));
    },
    function capture( _item )
    {
        if (_item == null) return null;
        local maxAmmo = -1, ammo = -1;
        try
        {
            local measured = _item.getAmmoMax();
            if (measured > 0)
            {
                maxAmmo = measured.tointeger();
                ammo = _item.getAmmo().tointeger();
            }
        }
        catch(e) { maxAmmo = -1; ammo = -1; } // Not every vanilla item carries a counter.
        local cond = _item.m.Condition, cap = _item.m.ConditionMax;
        // Indestructible items may use the game's negative-condition sentinel.
        if (cond < 0 && cap < 0) { cond = 0; cap = 0; }
        local value = { condition = this.Math.round(cond * 100).tointeger(),
            conditionMax = this.Math.round(cap * 100).tointeger(), ammo = ammo, ammoMax = maxAmmo };
        if (this.valid(value)) return value;
        this.logWarning("COOP_QA_CAMPAIGN_GEAR_READ_REJECT slot=" + _item.getCurrentSlotType() +
            " cond=" + value.condition + " max=" + value.conditionMax +
            " ammo=" + value.ammo + " cap=" + value.ammoMax);
        return null;
    },
    function copy( _item, _state )
    {
        if (!this.valid(_state)) return false;
        local original = this.capture(_item);
        if (original == null || original.conditionMax != _state.conditionMax ||
            original.ammoMax != _state.ammoMax) return false;
        if (_item.m.ConditionMax >= 0) _item.setCondition(_state.condition / 100.0);
        if (_state.ammoMax >= 0) _item.setAmmo(_state.ammo);
        local actual = this.capture(_item);
        return actual != null && actual.condition == _state.condition && actual.ammo == _state.ammo;
    }
};
