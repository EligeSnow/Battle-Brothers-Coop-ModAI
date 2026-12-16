// Narrow post-battle health settlement for the all-survivors QA encounter.
this.coop_tactical_health_result <- {
    function boundedHealth( _hp, _max )
    {
        local a = typeof _hp, b = typeof _max;
        return (a == "integer" || a == "float") && (b == "integer" || b == "float") &&
            _max >= 1 && _max <= 300 && _hp >= 1 && _hp <= _max &&
            _hp.tointeger() == _hp && _max.tointeger() == _max;
    },
    function capture( _rows )
    {
        if (typeof _rows != "array" || _rows.len() != 6) return null;
        local proof = "", byRole = { party_A = [], party_B = [] };
        local actorIds = {};
        foreach (row in _rows)
        {
            if (!(row.Company in byRole) || row.Slot != byRole[row.Company].len() + 1 ||
                typeof row.WorldActorId != "integer" || row.WorldActorId == 0 ||
                row.Actor == null || !row.Actor.isAlive()) return null;
            local id = row.Company + ":" + row.WorldActorId;
            if (id in actorIds) return null;
            actorIds[id] <- true;
            local hp = row.Actor.getHitpoints(), maximum = row.Actor.getHitpointsMax();
            if (!this.boundedHealth(hp, maximum)) return null;
            byRole[row.Company].push({ id = row.WorldActorId, nameHex = row.NameHex,
                hp = hp.tointeger(), max = maximum.tointeger() });
            proof += ";" + row.Company + ":" + row.Slot + "," + row.WorldActorId +
                "," + hp.tointeger() + "," + maximum.tointeger();
        }
        if (byRole.party_A.len() != 3 || byRole.party_B.len() != 3) return null;
        return { proof = proof, byRole = byRole };
    },
    function applyOwn( _settled, _role, _worldRoster, _manifestCodec )
    {
        if (_settled == null || !(_role in _settled.byRole) || _worldRoster == null)
            return null;
        local actors = _worldRoster.getAll(), approved = _settled.byRole[_role];
        if (actors.len() != 3 || approved.len() != actors.len()) return null;
        local before = [];
        for (local i = 0; i < actors.len(); i = ++i)
        {
            local actor = actors[i], target = approved[i];
            if (actor == null || !actor.isAlive() || actor.getID() != target.id ||
                _manifestCodec.hexName(actor.getName()) != target.nameHex ||
                actor.getHitpointsMax() != target.max ||
                !this.boundedHealth(target.hp, target.max) ||
                !this.boundedHealth(actor.getHitpoints(), actor.getHitpointsMax())) return null;
            before.push(actor.getHitpoints());
        }
        local proof = "";
        for (local i = 0; i < actors.len(); i = ++i)
        {
            actors[i].setHitpoints(approved[i].hp);
            if (actors[i].getHitpoints() != approved[i].hp)
            {
                for (local j = 0; j <= i; j = ++j)
                    actors[j].setHitpoints(before[j]);
                return null;
            }
            proof += (i == 0 ? "" : ",") + before[i].tointeger() + ":" + approved[i].hp;
        }
        return proof;
    }
};
