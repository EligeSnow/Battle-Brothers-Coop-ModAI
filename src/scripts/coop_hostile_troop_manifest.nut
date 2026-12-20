// Read only replicated troop kinds/counts, never native entity bytes or
// peer-provided paths. Each client resolves the same reviewed base-game types.
this.coop_hostile_troop_manifest <- {
    // Exact paths from the stock tent defender list. Do not allow arbitrary
    // tactical/humans scripts or mix the nomad and generic manifest scopes.
    NomadPaths={
        NomadCutthroat="scripts/entity/tactical/humans/nomad_cutthroat",
        NomadArcher="scripts/entity/tactical/humans/nomad_archer",
        NomadSlinger="scripts/entity/tactical/humans/nomad_slinger",
        NomadOutlaw="scripts/entity/tactical/humans/nomad_outlaw",
        NomadLeader="scripts/entity/tactical/humans/nomad_leader",
        DesertDevil="scripts/entity/tactical/humans/desert_devil",
        Executioner="scripts/entity/tactical/humans/executioner",
        DesertStalker="scripts/entity/tactical/humans/desert_stalker"
    },

    function descriptor( _entry, _nomad=false )
    {
        if (typeof _entry.ID != "integer" || _entry.ID <= 0 || _entry.ID > 65535 ||
            typeof _entry.Variant != "integer" || _entry.Variant < 0 || _entry.Variant > 255 ||
            typeof _entry.Row != "integer" || _entry.Row < -128 || _entry.Row > 127 ||
            typeof _entry.Script != "string") return null;
        if (_nomad)
        {
            foreach (path in this.NomadPaths)
                if (path == _entry.Script) return _entry.ID+","+_entry.Variant+","+_entry.Row;
            return null;
        }
        local prefix="scripts/entity/tactical/enemies/";
        if (_entry.Script.find(prefix) != 0 || _entry.Script.len() <= prefix.len() || _entry.Script.len() > 112)
            return null;
        for (local i=prefix.len(); i<_entry.Script.len(); ++i)
        {
            local ch=_entry.Script[i];
            if ((ch < 97 || ch > 122) && (ch < 48 || ch > 57) && ch != 95) return null;
        }
        return _entry.ID+","+_entry.Variant+","+_entry.Row;
    },

    function localCatalog( _templates, _nomad=false )
    {
        local byToken={}, byNative={};
        foreach (name, t in _templates)
        {
            if (typeof name != "string" || name.len() < 1 || name.len() > 40 || typeof t != "table" ||
                !("ID" in t) || !("Variant" in t) || !("Row" in t) || !("Script" in t)) continue;
            local clean=true;
            foreach (ch in name)
                if ((ch < 65 || ch > 90) && (ch < 97 || ch > 122) && (ch < 48 || ch > 57) && ch != 95)
                    clean=false;
            if (_nomad && (!(name in this.NomadPaths) || this.NomadPaths[name] != t.Script)) continue;
            local key=this.descriptor(t,_nomad);
            if (!clean || key == null) continue;
            // Some stock variants share numeric IDs but use distinct scripts.
            // Send a local catalogue token, never a script path.
            local token=key+","+name, identity=key+"|"+t.Script;
            byToken[token] <- { Script=t.Script, Identity=identity, Type=t.ID, Variant=t.Variant, Row=t.Row };
            if (!(identity in byNative)) byNative[identity] <- token;
            else if (token < byNative[identity]) byNative[identity]=token;
        }
        return { ByToken=byToken, ByNative=byNative, Nomad=_nomad };
    },

    function encode( _opponent, _keys )
    {
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (typeof _opponent != "string" || !codec.boundedDecimal(_opponent,"2147483647") ||
            _opponent == "0" || typeof _keys != "array" || _keys.len() < 1 || _keys.len() > 24)
            return null;
        local sorted=clone _keys;
        sorted.sort();
        local wire="HT1;opponent="+_opponent+";troops=";
        foreach (i, key in sorted) wire+=(i == 0 ? "" : "|")+key;
        return wire;
    },

    function capture( _entity, _catalog )
    {
        if (_entity == null || !_entity.isAlive() || !_entity.isParty() || _entity.isAlliedWithPlayer())
            return null;
        return this.captureRows(_entity.getID().tostring(),_entity.getTroops(),_catalog);
    },

    function captureRows( _opponent, troops, _catalog )
    {
        local keys=[];
        if (troops == null || troops.len() < 1 || troops.len() > 24) return null;
        foreach (t in troops)
        {
            local key=this.descriptor(t,("Nomad" in _catalog) && _catalog.Nomad);
            if (key == null) return null;
            local identity=key+"|"+t.Script;
            if (!(identity in _catalog.ByNative)) return null;
            keys.push(_catalog.ByNative[identity]);
        }
        return this.encode(_opponent, keys);
    },

    function decode( _wire, _expectedOpponent, _catalog )
    {
        if (typeof _wire != "string" || _wire.len() < 29 || _wire.len() > 1460) return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local f=codec.pieces(_wire,59);
        if (f.len() != 3 || f[0] != "HT1" || f[1] != "opponent="+_expectedOpponent ||
            f[2].len() < 8 || f[2].slice(0,7) != "troops=") return null;
        local keys=codec.pieces(f[2].slice(7),124);
        if (this.encode(_expectedOpponent,keys) != _wire) return null;
        local rows=[];
        foreach (key in keys)
        {
            if (!(key in _catalog.ByToken)) return null;
            local row=_catalog.ByToken[key];
            if (_catalog.ByNative[row.Identity] != key) return null;
            rows.push({ Type=row.Type, Variant=row.Variant, Row=row.Row, Script=row.Script });
        }
        return rows;
    }
};
