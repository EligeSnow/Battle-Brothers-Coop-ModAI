// Decode the bridge's authenticated E1 read-only encounter view.
// Numeric IDs stay strings because Squirrel integers are 32-bit.
this.coop_encounter_snapshot <- {
    function boundedDecimal( _s, _max )
    {
        if (_s.len() == 0 || _s.len() > _max.len() || (_s.len() > 1 && _s[0] == 48)) return false;
        local relation=0;
        for (local i=0;i<_s.len();++i)
        {
            if (_s[i] < 48 || _s[i] > 57) return false;
            if (relation == 0 && _s.len() == _max.len() && _s[i] != _max[i])
                relation = _s[i] < _max[i] ? -1 : 1;
        }
        return relation <= 0;
    },

    function pieces( _s, _delimiter )
    {
        local out=[], start=0;
        for (local i=0;i<_s.len();++i)
        {
            if (_s[i] != _delimiter) continue;
            out.push(_s.slice(start,i));
            start=i+1;
        }
        out.push(_s.slice(start));
        return out;
    },

    function record( _s, _prefix )
    {
        if (_s.len() < 2 || _s.slice(0,2) != _prefix) return null;
        local row=this.pieces(_s.slice(2),44);
        if (row.len() != 5 || !this.boundedDecimal(row[0],"18446744073709551615") ||
            !this.boundedDecimal(row[1],"4294967295") || !this.boundedDecimal(row[2],"2") ||
            !this.boundedDecimal(row[3],"4") || (row[4] != "A" && row[4] != "B")) return null;
        if (row[0] == "0")
        {
            return row[1] == "0" && row[2] == "0" && row[3] == "0" && row[4] == "A"
                ? { Id="0", Opponent="0", Entry=0, Edge=0, Authority="party_A" } : null;
        }
        if (row[1] == "0" || ((row[2] == "2") != (row[3] != "0"))) return null;
        return { Id=row[0], Opponent=row[1], Entry=row[2].tointeger(),
            Edge=row[3].tointeger(), Authority="party_" + row[4] };
    },

    function decode( _wire )
    {
        if (typeof _wire != "string" || _wire.len() < 23 || _wire.len() > 160) return null;
        local f=this.pieces(_wire,59);
        if (f.len() != 4 || f[0] != "E1" || f[1].len() < 5 || f[1].slice(0,4) != "seq=") return null;
        local seq=f[1].slice(4);
        if (!this.boundedDecimal(seq,"18446744073709551615") || seq == "0") return null;
        local a=this.record(f[2],"A="), b=this.record(f[3],"B=");
        if (a == null || b == null) return null;
        if (a.Id != "0" && a.Id == b.Id)
        {
            if (a.Opponent != b.Opponent || a.Authority != b.Authority ||
                (a.Entry == 0 && b.Entry == 0) ||
                (a.Entry == 0 && a.Authority != "party_A") ||
                (b.Entry == 0 && b.Authority != "party_B")) return null;
        }
        else if ((a.Id != "0" && a.Authority != "party_A") ||
                 (b.Id != "0" && b.Authority != "party_B") ||
                 (a.Id != "0" && a.Opponent == b.Opponent)) return null;
        return { Revision=seq, A=a, B=b };
    },

    function forRole( _view, _role )
    {
        if (_view == null || (_role != "party_A" && _role != "party_B")) return null;
        return _role == "party_A" ? _view.A : _view.B;
    }
};
