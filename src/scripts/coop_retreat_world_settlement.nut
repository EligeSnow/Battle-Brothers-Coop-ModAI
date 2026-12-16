// All-survivor withdrawal settlement. The campaign controller must verify a
// matching per-company receipt before calling this. Assets, loot and the
// native enemy company are deliberately outside the API.
this.coop_retreat_world_settlement <- {
    m = { Applied = null },

    function livingIntegerHealth( _hp, _max )
    {
        local a = typeof _hp, b = typeof _max;
        return (a == "integer" || a == "float") && (b == "integer" || b == "float") &&
            _max >= 1 && _max <= 300 && _hp >= 1 && _hp <= _max &&
            _hp.tointeger() == _hp && _max.tointeger() == _max;
    },

    function capture( _rows, _retreatRoster, _role, _battle )
    {
        if (typeof _rows != "array" || _retreatRoster == null ||
            (_role != "party_A" && _role != "party_B") || typeof _battle != "string" ||
            _battle.len() == 0 || _battle.len() > 20) return null;
        local codec = this.new("scripts/coop_tactical_kit_state");
        local gear = this.new("scripts/coop_tactical_gear_result");
        local withdrawn = {};
        foreach (survivor in _retreatRoster.getAll())
        {
            if (survivor == null || !survivor.isAlive() || survivor.isPlacedOnMap()) return null;
            local key = "" + survivor.getID();
            if (key in withdrawn) return null;
            withdrawn[key] <- true;
        }
        local proof = "RETREAT_SETTLEMENT1;battle=" + _battle + ";company=" + _role;
        local known = {}, rows = [];
        foreach (row in _rows)
        {
            if (row.Company != _role) continue;
            local actor = row.Actor;
            if (row.Slot != rows.len()+1 || actor == null || !actor.isAlive() ||
                !(("" + actor.getID()) in withdrawn) || typeof row.WorldActorId != "integer" ||
                row.WorldActorId <= 0 || (("" + row.WorldActorId) in known)) return null;
            local hp = actor.getHitpoints(), maximum = actor.getHitpointsMax();
            if (!this.livingIntegerHealth(hp,maximum)) return null;
            local kit = gear.items(actor,codec);
            if (kit == null) return null;
            local settled = [];
            foreach (record in kit) settled.push({ state=record.state });
            known["" + row.WorldActorId] <- true;
            rows.push({ id=row.WorldActorId, nameHex=row.NameHex, hp=hp.tointeger(),
                maximum=maximum.tointeger(), items=settled });
            proof += ";" + row.Slot + "," + row.WorldActorId + "," + hp.tointeger() + "," +
                maximum.tointeger() + "|" + gear.key(settled);
        }
        if (rows.len() == 0 || rows.len() > 64) return null;
        return { Battle=_battle, Role=_role, Rows=rows, Proof=proof };
    },

    function applyOwn( _settled, _receipt, _role, _battle, _worldRoster )
    {
        if (_settled == null || _worldRoster == null || _settled.Role != _role ||
            _settled.Battle != _battle || _settled.Proof != _receipt) return null;
        local key = _battle + ":" + _role;
        if (this.m.Applied != null && key in this.m.Applied) return null;
        local codec = this.new("scripts/coop_tactical_kit_state");
        local names = this.new("scripts/coop_tactical_roster_manifest");
        local gear = this.new("scripts/coop_tactical_gear_result");
        local fighters = _worldRoster.getAll(), rows = _settled.Rows;
        if (fighters.len() == 0 || fighters.len() != rows.len()) return null;
        local edits = [], beforeHP = [], proof = "RETREAT_SETTLEMENT1;battle=" + _battle + ";company=" + _role;
        for (local i=0; i<fighters.len(); ++i)
        {
            local actor = fighters[i], target = rows[i];
            if (actor == null || !actor.isAlive() || actor.getID() != target.id ||
                names.hexName(actor.getName()) != target.nameHex || actor.getHitpointsMax() != target.maximum ||
                !this.livingIntegerHealth(target.hp,target.maximum)) return null;
            beforeHP.push(actor.getHitpoints());
            local items = gear.items(actor,codec);
            if (items == null || items.len() != target.items.len()) return null;
            for (local j=0; j<items.len(); ++j)
            {
                local before = items[j].state, after = target.items[j].state;
                if (!codec.valid(after) || before.slot != after.slot || before.classHash != after.classHash ||
                    before.conditionMax != after.conditionMax || before.ammoMax != after.ammoMax ||
                    after.condition > before.condition || after.ammo > before.ammo) return null;
                if (before.condition != after.condition || before.ammo != after.ammo)
                    edits.push({ object=items[j].actorItem, before=before, after=after });
            }
            proof += ";" + (i+1) + "," + target.id + "," + target.hp + "," +
                target.maximum + "|" + gear.key(target.items);
        }
        if (proof != _receipt) return null;
        local tx = { codec=codec, edits=edits };
        if (!gear.apply(tx)) return null;
        for (local i=0; i<fighters.len(); ++i)
        {
            fighters[i].setHitpoints(rows[i].hp);
            if (fighters[i].getHitpoints() != rows[i].hp)
            {
                gear.rollback(tx);
                for (local j=0; j<=i; ++j) fighters[j].setHitpoints(beforeHP[j]);
                return null;
            }
        }
        if (this.m.Applied == null) this.m.Applied = {};
        this.m.Applied[key] <- true;
        return { Count=fighters.len(), GearChanges=edits.len() };
    }
};
