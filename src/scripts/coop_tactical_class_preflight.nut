// Read-only preflight of exact 1.5.0.15 item/skill class registry.
// Resolves serializer ClassNameHash without constructing or restoring objects.
this.coop_tactical_class_preflight <- {
    function validId( _id )
    {
        if (typeof _id != "string" || _id.len() == 0 || _id.len() > 64)
            return false;
        for (local i = 0; i < _id.len(); i = ++i)
        {
            local c = _id[i] & 255;
            if (!((c >= 48 && c <= 57) || (c >= 65 && c <= 90) ||
                (c >= 97 && c <= 122) || c == 58 || c == 95 || c == 45))
                return false;
        }
        return true;
    },
    function validPath( _path, _kind )
    {
        if (typeof _path != "string" || _path.len() < 15 ||
            _path.len() > 160 || _path.find("..") != null ||
            _path.find("\\") != null || _path.find("//") != null)
            return false;
        local prefix = _kind == "I" ? "scripts/items/" : "scripts/skills/";
        if (_path.slice(0, prefix.len()) != prefix) return false;
        for (local i = 0; i < _path.len(); i = ++i)
        {
            local c = _path[i] & 255;
            if (!((c >= 48 && c <= 57) || (c >= 65 && c <= 90) ||
                (c >= 97 && c <= 122) || c == 47 || c == 95 ||
                c == 45 || c == 46)) return false;
        }
        return true;
    },
    function resolve( _io, _hash, _kind )
    {
        if (typeof _hash != "integer") return null;
        local path;
        local reverse;
        try
        {
            path = _io.scriptFilenameByHash(_hash);
            if (!this.validPath(path, _kind)) return null;
            reverse = _io.scriptHashByFilename(path);
        }
        catch (e) { return null; }
        return typeof reverse == "integer" && reverse == _hash ? path : null;
    },
    function captureActor( _actor, _io, _sourceId )
    {
        if (_actor == null || _io == null || !this.validId(_sourceId))
            return null;
        local itemSource;
        local skillSource;
        try
        {
            itemSource = _actor.getItems().getAllItems();
            skillSource = _actor.getSkills().m.Skills;
        }
        catch (e) { return null; }
        if (typeof itemSource != "array" || itemSource.len() > 32 ||
            typeof skillSource != "array" || skillSource.len() > 512)
            return null;
        local records = [];
        local itemCount = 0;
        local skillCount = 0;
        foreach (item in itemSource)
        {
            if (item == null) return null;
            local slot;
            try { slot = item.getCurrentSlotType(); }
            catch (e) { return null; }
            if (typeof slot != "integer" || slot < 0 || slot > 255 ||
                !("ClassNameHash" in item)) return null;
            local path = this.resolve(_io, item.ClassNameHash, "I");
            if (path == null) return null;
            records.push({ kind = "I", slot = slot,
                hash = item.ClassNameHash, path = path });
            itemCount++;
        }
        foreach (skill in skillSource)
        {
            if (skill == null) return null;
            local saved;
            try { saved = skill.isSerialized(); }
            catch (e) { return null; }
            if (typeof saved != "bool") return null;
            if (!saved) continue;
            if (skillCount >= 128 || !("ClassNameHash" in skill)) return null;
            local path = this.resolve(_io, skill.ClassNameHash, "S");
            if (path == null) return null;
            records.push({ kind = "S", slot = 0,
                hash = skill.ClassNameHash, path = path });
            skillCount++;
        }
        local out = "CL1|" + _sourceId + "|" + itemCount + "|" +
            skillCount + "\n";
        foreach (record in records)
        {
            out += record.kind + "|" +
                (record.kind == "I" ? record.slot + "|" : "") +
                record.hash + "|" + record.path + "\n";
            if (out.len() > 16384) return null;
        }
        return { sourceId = _sourceId, items = itemCount,
            skills = skillCount, bytes = out.len(), text = out,
            records = records };
    }
};
