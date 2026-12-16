// Read-only capture of this client's vanilla company resources, exact 1.5.0.15.
// The remote company's report is cached separately; World.Assets is never
// overwritten with another company's values.
//
// Native request: A1;id=party_A;money=N;food=N;ammo=N;parts=N;medicine=N;brothers=N
// Native snapshot: AS1;seq=U64;seed=U64;id=party_B;money=N;food=N;ammo=N;
//                  parts=N;medicine=N;brothers=N
this.coop_company_assets <- {
    m = {
        LocalId = null,
        RemoteId = null,
        ExpectedSeed = null,
        LastRemoteSequence = "0",
        LastRemoteText = null,
        RemoteAssets = null
    },

    function validU64( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 || _value.len() > 20 ||
            (_value.len() > 1 && _value[0] == 48)) return false;
        for (local i = 0; i < _value.len(); i = ++i)
        {
            if (_value[i] < 48 || _value[i] > 57) return false;
        }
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

    function parseBounded( _value, _maximum )
    {
        if (!this.validU64(_value) || this.compareDecimal(_value, _maximum) > 0) return null;
        return _value.tointeger();
    },

    function validLocal( _value, _maximum )
    {
        return (typeof _value == "integer" || typeof _value == "float") &&
            _value >= 0 && _value <= _maximum && _value.tointeger() == _value;
    },

    function configure( _localId, _expectedSeed )
    {
        if (_localId != "party_A" && _localId != "party_B") return false;
        if (typeof _expectedSeed == "integer") _expectedSeed = "" + _expectedSeed;
        if (!this.validU64(_expectedSeed)) return false;
        if (this.m.LocalId != null)
            return this.m.LocalId == _localId && this.m.ExpectedSeed == _expectedSeed;
        this.m.LocalId = _localId;
        this.m.RemoteId = _localId == "party_A" ? "party_B" : "party_A";
        this.m.ExpectedSeed = _expectedSeed;
        return true;
    },

    function captureLocal()
    {
        if (this.m.LocalId == null || this.World == null || this.World.Assets == null ||
            this.World.getPlayerRoster() == null) return null;
        local assets = this.World.Assets;
        local report = {
            id = this.m.LocalId,
            money = assets.getMoney(),
            food = assets.getFood(),
            ammo = assets.getAmmo(),
            parts = assets.getArmorParts(),
            medicine = assets.getMedicine(),
            brothers = this.World.getPlayerRoster().getSize()
        };
        if (!this.validLocal(report.money, 1000000000) ||
            !this.validLocal(report.food, 1000000) ||
            !this.validLocal(report.ammo, 1000000) ||
            !this.validLocal(report.parts, 1000000) ||
            !this.validLocal(report.medicine, 1000000) ||
            !this.validLocal(report.brothers, 64)) return null;
        report.money = report.money.tointeger();
        report.food = report.food.tointeger();
        report.ammo = report.ammo.tointeger();
        report.parts = report.parts.tointeger();
        report.medicine = report.medicine.tointeger();
        report.brothers = report.brothers.tointeger();
        return report;
    },

    function encodeLocal()
    {
        local report = this.captureLocal();
        if (report == null) return null;
        return "A1;id=" + report.id +
            ";money=" + report.money +
            ";food=" + report.food +
            ";ammo=" + report.ammo +
            ";parts=" + report.parts +
            ";medicine=" + report.medicine +
            ";brothers=" + report.brothers;
    },

    function getRemoteAssets()
    {
        local report = this.m.RemoteAssets;
        if (report == null) return null;
        return {
            id = report.id,
            money = report.money,
            food = report.food,
            ammo = report.ammo,
            parts = report.parts,
            medicine = report.medicine,
            brothers = report.brothers
        };
    },

    function acceptRemote( _text )
    {
        if (this.m.LocalId == null || typeof _text != "string" || _text.len() > 180) return false;
        local fields = [];
        local begin = 0;
        for (local i = 0; i < _text.len(); i = ++i)
        {
            if (_text[i] == 59)
            {
                fields.push(_text.slice(begin, i));
                begin = i + 1;
            }
        }
        fields.push(_text.slice(begin));
        if (fields.len() != 10 || fields[0] != "AS1" ||
            fields[1].slice(0, 4) != "seq=" ||
            fields[2].slice(0, 5) != "seed=" ||
            fields[3] != "id=" + this.m.RemoteId ||
            fields[4].slice(0, 6) != "money=" ||
            fields[5].slice(0, 5) != "food=" ||
            fields[6].slice(0, 5) != "ammo=" ||
            fields[7].slice(0, 6) != "parts=" ||
            fields[8].slice(0, 9) != "medicine=" ||
            fields[9].slice(0, 9) != "brothers=") return false;
        local sequence = fields[1].slice(4);
        local seed = fields[2].slice(5);
        if (!this.validU64(sequence) || sequence == "0" ||
            !this.validU64(seed) || seed != this.m.ExpectedSeed) return false;
        local order = this.compareDecimal(sequence, this.m.LastRemoteSequence);
        if (order == 0) return _text == this.m.LastRemoteText;
        if (order < 0) return false;
        local money = this.parseBounded(fields[4].slice(6), "1000000000");
        local food = this.parseBounded(fields[5].slice(5), "1000000");
        local ammo = this.parseBounded(fields[6].slice(5), "1000000");
        local parts = this.parseBounded(fields[7].slice(6), "1000000");
        local medicine = this.parseBounded(fields[8].slice(9), "1000000");
        local brothers = this.parseBounded(fields[9].slice(9), "64");
        if (money == null || food == null || ammo == null || parts == null ||
            medicine == null || brothers == null) return false;
        this.m.RemoteAssets = {
            id = this.m.RemoteId,
            money = money,
            food = food,
            ammo = ammo,
            parts = parts,
            medicine = medicine,
            brothers = brothers
        };
        this.m.LastRemoteSequence = sequence;
        this.m.LastRemoteText = _text;
        return true;
    }
};
