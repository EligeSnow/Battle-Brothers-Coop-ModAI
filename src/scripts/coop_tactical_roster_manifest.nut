// Read-only, bounded roster manifest for exact GOG 1.5.0.15.
// It identifies actors and their visible battle-relevant types. It is NOT a
// player.onSerialize clone: item/skill instance state, perks, injuries, XP,
// appearance and many effects remain in vanilla's nested binary save format.
// RM1 is ASCII and at most 16384 bytes, suitable for a new WorldData kind.
this.coop_tactical_roster_manifest <- {
    m = {
        LocalId = null,
        RemoteId = null,
        Seed = null,
        LastRemoteRevision = "0",
        LastRemoteText = null,
        RemoteRoster = null, ExtendedItems = false, KitState = null
    },

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
            if (_value[i] < 48 || _value[i] > 57) return false;
        if (_value.len() == 20)
        {
            local maxU64 = "18446744073709551615";
            for (local i = 0; i < 20; i = ++i)
            {
                if (_value[i] > maxU64[i]) return false;
                if (_value[i] < maxU64[i]) break;
            }
        }
        return true;
    },

    function compareDecimal( _left, _right )
    {
        if (_left.len() != _right.len()) return _left.len() > _right.len() ? 1 : -1;
        for (local i = 0; i < _left.len(); i = ++i)
        {
            if (_left[i] > _right[i]) return 1;
            if (_left[i] < _right[i]) return -1;
        }
        return 0;
    },

    function validNumber( _value, _maximum )
    {
        return (typeof _value == "integer" || typeof _value == "float") &&
            _value >= 0 && _value <= _maximum && _value.tointeger() == _value;
    },

    function parseNumber( _value, _maximum )
    {
        if (!this.validU64(_value) ||
            this.compareDecimal(_value, "" + _maximum) > 0) return null;
        return _value.tointeger();
    },

    function parseS32( _value )
    {
        if (typeof _value != "string" || _value.len() == 0) return null;
        local negative = _value[0] == 45;
        local digits = negative ? _value.slice(1) : _value;
        if (!this.validU64(digits) || (negative && digits == "0")) return null;
        if (this.compareDecimal(digits, negative ? "2147483648" : "2147483647") > 0)
            return null;
        return _value.tointeger();
    },

    function splitChar( _text, _separator )
    {
        local parts = [];
        local begin = 0;
        for (local i = 0; i < _text.len(); i = ++i)
        {
            if (_text[i] == _separator)
            {
                parts.push(_text.slice(begin, i));
                begin = i + 1;
            }
        }
        parts.push(_text.slice(begin));
        return parts;
    },

    function hexName( _name )
    {
        if (typeof _name != "string" || _name.len() == 0 || _name.len() > 96)
            return null;
        local digits = "0123456789ABCDEF";
        local out = "";
        for (local i = 0; i < _name.len(); i = ++i)
        {
            local byte = _name[i] & 255;
            if (byte < 32 || byte == 127) return null;
            out += digits.slice(byte >> 4, (byte >> 4) + 1) +
                digits.slice(byte & 15, (byte & 15) + 1);
        }
        return out;
    },

    function unhexName( _hex )
    {
        if (typeof _hex != "string" || _hex.len() == 0 ||
            _hex.len() > 192 || (_hex.len() & 1) != 0) return null;
        local out = "";
        local digits = "0123456789ABCDEF";
        for (local i = 0; i < _hex.len(); i += 2)
        {
            local high = digits.find(_hex.slice(i, i + 1));
            local low = digits.find(_hex.slice(i + 1, i + 2));
            if (high == null || low == null || high * 16 + low < 32 ||
                high * 16 + low == 127) return null;
            out += format("%c", high * 16 + low);
        }
        return out;
    },

    function configure( _localId, _seed, _extendedItems = false )
    {
        if ((_localId != "party_A" && _localId != "party_B") ||
            !this.validU64(_seed)) return false;
        if (this.m.LocalId != null)
            return this.m.LocalId == _localId && this.m.Seed == _seed &&
                this.m.ExtendedItems == _extendedItems;
        if (typeof _extendedItems != "bool") return false;
        this.m.ExtendedItems = _extendedItems;
        if (_extendedItems) this.m.KitState = this.new("scripts/coop_tactical_kit_state");
        this.m.LocalId = _localId;
        this.m.RemoteId = _localId == "party_A" ? "party_B" : "party_A";
        this.m.Seed = _seed;
        return true;
    },

    function captureLocal( _roster )
    {
        if (this.m.LocalId == null || _roster == null) return null;
        local source = _roster.getAll();
        if (typeof source != "array" || source.len() > 64) return null;
        local brothers = [];
        local seen = {};
        foreach (p in source)
        {
            local id = p.getID();
            local name = p.getName();
            local nameHex = this.hexName(name);
            local level = p.getLevel();
            local formation = p.getPlaceInFormation();
            local hp = p.getHitpoints();
            local hpMax = p.getHitpointsMax();
            local ap = p.getActionPoints();
            local apMax = p.getActionPointsMax();
            local fatigue = p.getFatigue();
            local fatigueMax = p.getFatigueMax();
            local morale = p.getMoraleState();
            if (typeof id != "integer" || id == 0 ||
                ("" + id) in seen || nameHex == null ||
                !this.validNumber(level, 255) || level == 0 ||
                !this.validNumber(formation, 255) ||
                !this.validNumber(hp, 10000) || !this.validNumber(hpMax, 10000) ||
                !this.validNumber(ap, 50) || !this.validNumber(apMax, 50) ||
                !this.validNumber(fatigue, 1000) ||
                !this.validNumber(fatigueMax, 1000) ||
                !this.validNumber(morale, 10)) return null;
            seen["" + id] <- true;
            local items = [];
            local itemSource = p.getItems().getAllItems();
            if (typeof itemSource != "array" || itemSource.len() > 32) return null;
            foreach (item in itemSource)
            {
                local slot = item.getCurrentSlotType();
                if (!this.validNumber(slot, 255) ||
                    typeof item.ClassNameHash != "integer") return null;
                local found = { slot = slot.tointeger(), classHash = item.ClassNameHash };
                if (this.m.ExtendedItems)
                {
                    local state = this.m.KitState.capture(item);
                    if (state == null) return null;
                    foreach (key, val in state) found[key] <- val;
                }
                items.push(found);
            }
            local skills = [];
            local skillSource = p.getSkills().m.Skills;
            if (typeof skillSource != "array") return null;
            foreach (skill in skillSource)
            {
                if (skill.isSerialized())
                {
                    if (typeof skill.ClassNameHash != "integer" || skills.len() >= 128)
                        return null;
                    skills.push(skill.ClassNameHash);
                }
            }
            brothers.push({ id = id.tointeger(), name = name, nameHex = nameHex,
                level = level.tointeger(), formation = formation.tointeger(),
                hp = hp.tointeger(), hpMax = hpMax.tointeger(),
                ap = ap.tointeger(), apMax = apMax.tointeger(),
                fatigue = fatigue.tointeger(), fatigueMax = fatigueMax.tointeger(),
                morale = morale.tointeger(), items = items, skills = skills });
        }
        return { id = this.m.LocalId, seed = this.m.Seed, brothers = brothers };
    },

    function encodeReport( _report, _revision )
    {
        if (typeof _report != "table" ||
            !("id" in _report) || !("seed" in _report) ||
            !("brothers" in _report) ||
            typeof _report.brothers != "array" ||
            !this.validU64(_revision) || _revision == "0" ||
            (_report.id != "party_A" && _report.id != "party_B") ||
            !this.validU64(_report.seed) || _report.brothers.len() > 64) return null;
        local out = (this.m.ExtendedItems ? "RM2|" : "RM1|") + _report.id + "|" + _report.seed + "|" + _revision +
            "|" + _report.brothers.len() + "\n";
        local seen = {};
        foreach (b in _report.brothers)
        {
            if (typeof b != "table" || typeof b.id != "integer" ||
                b.id == 0 || ("" + b.id) in seen ||
                this.hexName(b.name) != b.nameHex ||
                !this.validNumber(b.level, 255) || b.level == 0 ||
                !this.validNumber(b.formation, 255) ||
                !this.validNumber(b.hp, 10000) ||
                !this.validNumber(b.hpMax, 10000) ||
                !this.validNumber(b.ap, 50) ||
                !this.validNumber(b.apMax, 50) ||
                !this.validNumber(b.fatigue, 1000) ||
                !this.validNumber(b.fatigueMax, 1000) ||
                !this.validNumber(b.morale, 10) ||
                typeof b.items != "array" || b.items.len() > 32 ||
                typeof b.skills != "array" || b.skills.len() > 128)
                return null;
            seen["" + b.id] <- true;
            foreach (item in b.items)
                if (!this.validNumber(item.slot, 255) ||
                    typeof item.classHash != "integer" ||
                    (this.m.ExtendedItems && !this.m.KitState.valid(item))) return null;
            foreach (hash in b.skills)
                if (typeof hash != "integer") return null;
            local line = b.id + "|" + b.nameHex + "|" + b.level + "|" +
                b.formation + "|" + b.hp + "|" + b.hpMax + "|" + b.ap + "|" +
                b.apMax + "|" + b.fatigue + "|" + b.fatigueMax + "|" +
                b.morale + "|" + b.items.len() + "|";
            foreach (i, item in b.items)
            {
                line += (i == 0 ? "" : ",") + item.slot + ":" + item.classHash;
                if (this.m.ExtendedItems) line += ":" + item.condition + ":" + item.conditionMax +
                    ":" + item.ammo + ":" + item.ammoMax;
            }
            line += "|" + b.skills.len() + "|";
            foreach (i, hash in b.skills)
                line += (i == 0 ? "" : ",") + hash;
            out += line + "\n";
            if (out.len() > 16384) return null;
        }
        return out.len() <= 16384 ? out : null;
    },

    function encodeLocal( _revision, _roster )
    {
        return this.encodeReport(this.captureLocal(_roster), _revision);
    },

    function parseReport( _text, _expectedId, _expectedSeed )
    {
        if (typeof _text != "string" || _text.len() > 16384 ||
            _text.len() < 12 || _text[_text.len() - 1] != 10) return null;
        local lines = this.splitChar(_text, 10);
        if (lines.len() < 2 || lines[lines.len() - 1] != "") return null;
        local header = this.splitChar(lines[0], 124);
        if (header.len() != 5 || header[0] != (this.m.ExtendedItems ? "RM2" : "RM1") ||
            header[1] != _expectedId || header[2] != _expectedSeed ||
            !this.validU64(header[3]) || header[3] == "0") return null;
        local count = this.parseNumber(header[4], 64);
        if (count == null || lines.len() != count + 2) return null;
        local brothers = [];
        local seen = {};
        for (local n = 0; n < count; n = ++n)
        {
            local f = this.splitChar(lines[n + 1], 124);
            if (f.len() != 15) return null;
            local id = this.parseS32(f[0]);
            local name = this.unhexName(f[1]);
            local level = this.parseNumber(f[2], 255);
            local formation = this.parseNumber(f[3], 255);
            local hp = this.parseNumber(f[4], 10000);
            local hpMax = this.parseNumber(f[5], 10000);
            local ap = this.parseNumber(f[6], 50);
            local apMax = this.parseNumber(f[7], 50);
            local fatigue = this.parseNumber(f[8], 1000);
            local fatigueMax = this.parseNumber(f[9], 1000);
            local morale = this.parseNumber(f[10], 10);
            local itemCount = this.parseNumber(f[11], 32);
            local skillCount = this.parseNumber(f[13], 128);
            if (id == null || id == 0 || ("" + id) in seen || name == null ||
                level == null || level == 0 || formation == null ||
                hp == null || hpMax == null || ap == null || apMax == null ||
                fatigue == null || fatigueMax == null ||
                morale == null || itemCount == null || skillCount == null)
                return null;
            seen["" + id] <- true;
            local items = [];
            if (itemCount > 0)
            {
                local parts = this.splitChar(f[12], 44);
                if (parts.len() != itemCount) return null;
                foreach (part in parts)
                {
                    local pair = this.splitChar(part, 58);
                    if (pair.len() != (this.m.ExtendedItems ? 6 : 2)) return null;
                    local slot = this.parseNumber(pair[0], 255);
                    local hash = this.parseS32(pair[1]);
                    if (slot == null || hash == null) return null;
                    local entry = { slot = slot, classHash = hash };
                    if (this.m.ExtendedItems)
                    {
                        entry.condition <- this.parseNumber(pair[2], 300000);
                        entry.conditionMax <- this.parseNumber(pair[3], 300000);
                        entry.ammo <- this.parseS32(pair[4]);
                        entry.ammoMax <- this.parseS32(pair[5]);
                        if (!this.m.KitState.valid(entry)) return null;
                    }
                    items.push(entry);
                }
            }
            else if (f[12] != "") return null;
            local skills = [];
            if (skillCount > 0)
            {
                local parts = this.splitChar(f[14], 44);
                if (parts.len() != skillCount) return null;
                foreach (part in parts)
                {
                    local hash = this.parseS32(part);
                    if (hash == null) return null;
                    skills.push(hash);
                }
            }
            else if (f[14] != "") return null;
            brothers.push({ id = id, name = name, nameHex = f[1], level = level,
                formation = formation, hp = hp, hpMax = hpMax,
                ap = ap, apMax = apMax, fatigue = fatigue,
                fatigueMax = fatigueMax, morale = morale,
                items = items, skills = skills });
        }
        local result = { id = header[1], seed = header[2], brothers = brothers,
            revision = header[3] };
        if (this.encodeReport(result, result.revision) != _text) return null;
        return result;
    },

    function acceptRemote( _text )
    {
        if (this.m.LocalId == null) return false;
        local report = this.parseReport(_text, this.m.RemoteId, this.m.Seed);
        if (report == null) return false;
        local order = this.compareDecimal(report.revision, this.m.LastRemoteRevision);
        if (order < 0 || (order == 0 && _text != this.m.LastRemoteText))
            return false;
        if (order > 0)
        {
            this.m.LastRemoteRevision = report.revision;
            this.m.LastRemoteText = _text;
            this.m.RemoteRoster = report;
        }
        return true;
    },

    function getRemoteRoster()
    {
        return this.m.RemoteRoster;
    }
};
