// Concrete encounter supplies from one native world party. The two
// allocations are deterministic and sum to the verified source amounts.
this.coop_campaign_loot_qa <- {
    function valid( _amounts )
    {
        if (typeof _amounts != "array" || _amounts.len() != 4) return false;
        foreach (i,n in _amounts)
            if (typeof n != "integer" || n < 0 || n > (i == 0 ? 500 : 50)) return false;
        return true;
    },
    function key( _amounts )
    {
        if (!this.valid(_amounts)) return null;
        return _amounts[0] + "," + _amounts[1] + "," + _amounts[2] + "," + _amounts[3];
    },
    function native( _party )
    {
        if (_party == null || !_party.isAlive()) return null;
        local loot = _party.getLoot();
        local values = [loot.Money, loot.Ammo, loot.ArmorParts, loot.Medicine];
        return this.valid(values) ? values : null;
    },
    function share( _total, _role )
    {
        if (!this.valid(_total) || (_role != "party_A" && _role != "party_B"))
            return null;
        local host = [(_total[0]*2/5).tointeger()];
        for (local i = 1; i < _total.len(); i = ++i) host.push(((_total[i]+1)/2).tointeger());
        if (_role == "party_A") return host;
        return [_total[0]-host[0],_total[1]-host[1],_total[2]-host[2],_total[3]-host[3]];
    },
    function read( _assets )
    {
        return [_assets.getMoney().tointeger(), _assets.getAmmo().tointeger(),
            _assets.getArmorParts().tointeger(), _assets.getMedicine().tointeger()];
    },
    function show( _values )
    {
        return _values[0] + "," + _values[1] + "," + _values[2] + "," + _values[3];
    },
    function raw( _assets )
    {
        return [_assets.m.Money, _assets.m.Ammo, _assets.m.ArmorParts, _assets.m.Medicine];
    },
    function prepare( _assets, _total, _role )
    {
        local share = this.share(_total,_role);
        if (_assets == null || share == null) return null;
        local caps = this.Const.Difficulty.MaxResources[_assets.getEconomicDifficulty()];
        local raw = this.raw(_assets);
        if (raw[1] + share[1] > caps.Ammo + _assets.m.AmmoMaxAdditional ||
            raw[2] + share[2] > caps.ArmorParts + _assets.m.ArmorPartsMaxAdditional ||
            raw[3] + share[3] > caps.Medicine + _assets.m.MedicineMaxAdditional)
            return null;
        return { assets=_assets, share=share, before=this.read(_assets), original=raw };
    },
    function rollback( _tx )
    {
        local current = this.raw(_tx.assets);
        _tx.assets.addMoney(_tx.original[0]-current[0]);
        _tx.assets.addAmmo(_tx.original[1]-current[1]);
        _tx.assets.addArmorParts(_tx.original[2]-current[2]);
        _tx.assets.addMedicine(_tx.original[3]-current[3]);
    },
    function apply( _tx )
    {
        local s=_tx.share;
        _tx.assets.addMoney(s[0]); _tx.assets.addAmmo(s[1]);
        _tx.assets.addArmorParts(s[2]); _tx.assets.addMedicine(s[3]);
        local after=this.read(_tx.assets);
        for (local i=0; i<after.len(); i=++i)
        {
            if (after[i] != _tx.before[i]+s[i])
            {
                this.rollback(_tx);
                return null;
            }
        }
        return after;
    }
};
