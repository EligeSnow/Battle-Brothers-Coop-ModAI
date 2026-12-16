// Pure admission window for End Turn. The caller supplies the authenticated
// transport role and must only commit after the actual game turn changes.
this.coop_tactical_command_window <- {
    Parser = null,
    Seed = null,
    Battle = null,
    Turn = null,
    Pending = null,
    Served = null,
    LastError = null,

    function fail( _reason )
    {
        this.LastError = _reason;
        return null;
    },

    function companyOK( _company )
    {
        return _company == "party_A" || _company == "party_B";
    },

    function idOK( _value )
    {
        return this.Parser != null && typeof _value == "string" &&
            _value != "0" && this.Parser.validU64(_value);
    },

    function compare( _a, _b )
    {
        if (_a.len() != _b.len()) return _a.len() < _b.len() ? -1 : 1;
        return _a == _b ? 0 : _a < _b ? -1 : 1;
    },

    function configure( _parser, _seed, _battle )
    {
        if (this.Parser != null) return false;
        this.Parser = _parser;
        if (!this.idOK(_seed) || !this.idOK(_battle))
        {
            this.Parser = null;
            return false;
        }
        this.Seed = _seed;
        this.Battle = _battle;
        this.Served = {};
        return true;
    },

    function recordTurn( _epoch, _slot, _company )
    {
        if (this.Pending != null || !this.idOK(_epoch) ||
            typeof _slot != "integer" || _slot < 1 || _slot > 64 ||
            !this.companyOK(_company) ||
            (this.Turn != null && this.compare(_epoch,this.Turn.Epoch) <= 0))
            return false;
        this.Turn = { Epoch = _epoch, Slot = _slot, Company = _company, Sealed = false };
        return true;
    },

    function checkedNumber( _text, _max )
    {
        local n = this.Parser.parseInteger(_text, 0, _max);
        return n != null && "" + n == _text ? n : null;
    },

    function checkMove( _move )
    {
        if (typeof _move != "table") return false;
        foreach (key in ["FromX", "FromY", "X", "Y", "AP", "Fatigue"])
        {
            if (!(key in _move) || typeof _move[key] != "integer" ||
                _move[key] < 0 || _move[key] > (key == "AP" ? 128 : key == "Fatigue" ? 10000 : 255))
                return false;
        }
        return _move.AP > 0 && !(_move.FromX == _move.X && _move.FromY == _move.Y);
    },

    function encode( _epoch, _slot, _company, _nonce, _move = null )
    {
        if (!this.idOK(_epoch) || !this.idOK(_nonce) || !this.companyOK(_company) ||
            typeof _slot != "integer" || _slot < 1 || _slot > 64) return null;
        local prefix = "TA1;seed=" + this.Seed + ";battle=" + this.Battle + ";epoch=" + _epoch +
            ";company=" + _company + ";slot=" + _slot + ";nonce=" + _nonce;
        if (_move == null) return prefix + ";kind=end-turn";
        if (!this.checkMove(_move)) return null;
        return prefix + ";kind=move;fromX=" + _move.FromX + ";fromY=" + _move.FromY +
            ";x=" + _move.X + ";y=" + _move.Y + ";ap=" + _move.AP + ";fat=" + _move.Fatigue;
    },

    function decode( _wire )
    {
        if (this.Parser == null || typeof _wire != "string" || _wire.len() > 200) return null;
        local f = this.Parser.splitStrict(_wire, 59, 14);
        if (f == null || (f.len() != 8 && f.len() != 14) || f[0] != "TA1" ||
            f[1] != "seed=" + this.Seed || f[2] != "battle=" + this.Battle ||
            f[3].slice(0,6) != "epoch=" || f[4].slice(0,8) != "company=" ||
            f[5].slice(0,5) != "slot=" || f[6].slice(0,6) != "nonce=") return null;
        local r = { Epoch = f[3].slice(6), Company = f[4].slice(8),
            Slot = this.Parser.parseInteger(f[5].slice(5), 1, 64), Nonce = f[6].slice(6),
            Wire = _wire, Move = null };
        if (f.len() == 14)
        {
            if (f[7] != "kind=move" || f[8].slice(0,6) != "fromX=" ||
                f[9].slice(0,6) != "fromY=" || f[10].slice(0,2) != "x=" ||
                f[11].slice(0,2) != "y=" || f[12].slice(0,3) != "ap=" ||
                f[13].slice(0,4) != "fat=") return null;
            r.Move = { FromX = this.checkedNumber(f[8].slice(6), 255),
                FromY = this.checkedNumber(f[9].slice(6), 255),
                X = this.checkedNumber(f[10].slice(2), 255),
                Y = this.checkedNumber(f[11].slice(2), 255),
                AP = this.checkedNumber(f[12].slice(3), 128),
                Fatigue = this.checkedNumber(f[13].slice(4), 10000) };
        }
        else if (f[7] != "kind=end-turn") return null;
        return this.encode(r.Epoch, r.Slot, r.Company, r.Nonce, r.Move) == _wire ? r : null;
    },

    function admit( _authenticatedRole, _wire )
    {
        this.LastError = null;
        local r = this.decode(_wire);
        if (r == null || !this.companyOK(_authenticatedRole) || r.Company != _authenticatedRole)
            return this.fail("invalid-or-unowned-command");
        if (r.Company in this.Served)
        {
            local prior = this.Served[r.Company];
            if (prior.Wire == r.Wire) return "REPLAY_COMMITTED";
            if (this.compare(r.Nonce, prior.Nonce) <= 0) return this.fail("reused-or-old-nonce");
        }
        if (this.Pending != null)
            return this.Pending.Wire == r.Wire ? "REPLAY_PENDING" : this.fail("transition-pending");
        if (this.Turn == null || this.Turn.Sealed || r.Epoch != this.Turn.Epoch ||
            r.Slot != this.Turn.Slot || r.Company != this.Turn.Company)
            return this.fail("not-active-owned-turn");
        this.Pending = r;
        return "PREPARED";
    },

    function commit( _wire, _observedEpoch, _observedNextSlot )
    {
        this.LastError = null;
        if (this.Pending == null || this.Pending.Wire != _wire || this.Pending.Move != null ||
            !this.idOK(_observedEpoch) || this.compare(_observedEpoch,this.Turn.Epoch) <= 0 ||
            typeof _observedNextSlot != "integer" || _observedNextSlot < 1 ||
            _observedNextSlot > 64 || _observedNextSlot == this.Turn.Slot)
            return this.fail("transition-not-observed");
        local r = this.Pending;
        this.Pending = null;
        this.Turn.Sealed = true;
        this.Served[r.Company] <- r;
        return "COMMITTED";
    },

    function commitMove( _wire, _epoch, _slot, _x, _y, _ap, _fatigue )
    {
        this.LastError = null;
        if (this.Pending == null || this.Pending.Wire != _wire || this.Pending.Move == null ||
            this.Turn == null || this.Turn.Sealed || _epoch != this.Turn.Epoch || _slot != this.Turn.Slot)
            return this.fail("move-not-pending");
        local m = this.Pending.Move;
        if (_x != m.X || _y != m.Y || typeof _ap != "integer" || _ap < 0 || _ap >= m.AP ||
            typeof _fatigue != "integer" || _fatigue <= m.Fatigue)
            return this.fail("move-outcome-not-observed");
        local r = this.Pending;
        this.Pending = null;
        this.Served[r.Company] <- r;
        return "COMMITTED";
    }
};
