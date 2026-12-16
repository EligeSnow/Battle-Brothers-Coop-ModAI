// Co-op-only patrol objective. It never writes to the vanilla contract manager,
// controls a company, or grants loot. Callers apply existing battle rewards separately.
this.coop_shared_patrol_qa <- {
    m = { Enemy = null, Battle = null, Votes = {}, State = "EMPTY" },

    function configure( _enemy, _battle )
    {
        if (typeof _enemy != "integer" || _enemy <= 0 ||
            typeof _battle != "string" || _battle == "" || _battle.len() > 16)
            return false;
        for (local i = 0; i < _battle.len(); i = ++i)
            if (_battle[i] < 48 || _battle[i] > 57) return false;
        if (_battle[0] == 48) return false;
        if (this.m.State != "EMPTY")
            return this.m.Enemy == _enemy && this.m.Battle == _battle;
        this.m.Enemy = _enemy;
        this.m.Battle = _battle;
        this.m.State = "OFFERED";
        return true;
    },

    function vote( _role, _choice )
    {
        if ((_role != "party_A" && _role != "party_B") || typeof _choice != "bool")
            return false;
        if (_role in this.m.Votes) return this.m.Votes[_role] == _choice;
        if (this.m.State != "OFFERED") return false;
        this.m.Votes[_role] <- _choice;
        if (!_choice) this.m.State = "DECLINED";
        else if ("party_A" in this.m.Votes && "party_B" in this.m.Votes)
            this.m.State = "ACTIVE";
        return true;
    },

    function complete( _enemy, _battle, _victory )
    {
        if (_victory != true || _enemy != this.m.Enemy || _battle != this.m.Battle)
            return false;
        if (this.m.State == "COMPLETED") return true;
        if (this.m.State != "ACTIVE") return false;
        this.m.State = "COMPLETED";
        return true;
    },

    function getState() { return this.m.State; },
    function key()
    {
        if (this.m.State == "EMPTY") return "";
        return "PATROL1;" + this.m.Battle + ";" + this.m.Enemy + ";" + this.m.State;
    }
};
