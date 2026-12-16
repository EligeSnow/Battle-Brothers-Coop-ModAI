// A campaign-side credit for a confirmed scoped win. Each role touches only
// its own assets and own persistent flags. Clearing a scope is not a payout.
this.coop_scoped_campaign_payout <- {
    function key( _q )
    {
        if (_q == null || (_q.Role != "party_A" && _q.Role != "party_B") ||
            typeof _q.Seed != "string" || typeof _q.Encounter != "string" ||
            typeof _q.Opponent != "string" || typeof _q.Receipt != "string") return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (!codec.boundedDecimal(_q.Seed,"18446744073709551615") ||
            !codec.boundedDecimal(_q.Encounter,"18446744073709551615") || _q.Encounter == "0" ||
            !codec.boundedDecimal(_q.Opponent,"2147483647") || _q.Opponent == "0") return null;
        local v=codec.pieces(_q.Receipt,59);
        if (v.len() != 7 || v[0] != "WV1" || v[1] != "seed="+_q.Seed || v[2] != "id="+_q.Encounter ||
            v[3] != "opponent="+_q.Opponent || v[4].len() < 7 || v[4].slice(0,6) != "epoch=" ||
            v[5].len() < 8 || v[5].slice(0,7) != "digest=" || v[6].len() < 7 || v[6].slice(0,6) != "nonce=")
            return null;
        if (!codec.boundedDecimal(v[4].slice(6),"18446744073709551615") || v[4].slice(6) == "0" ||
            !codec.boundedDecimal(v[5].slice(7),"65520") ||
            !codec.boundedDecimal(v[6].slice(6),"18446744073709551615") || v[6].slice(6) == "0")
            return null;
        // Do not include a per-process actor or tile ID, or the replay nonce.
        // The native opponent is bound before the fight, and is retired with
        // this payout; using the same victory under a different nonce cannot pay twice.
        return "BBCoopPaid1_"+_q.Seed+"_"+_q.Opponent+"_"+_q.Role;
    },

    function prepare( _q, _assets, _flags )
    {
        local key=this.key(_q);
        if (key == null || _flags == null || _flags.getAsInt(key) != 0) return null;
        local loot=this.new("scripts/coop_campaign_loot_qa");
        local before=loot.prepare(_assets,_q.Total,_q.Role);
        if (before == null) return null;
        return { Key=key, Receipt=_q.Receipt, Role=_q.Role, Ticket=before };
    },

    function apply( _q, _tx, _view, _assets, _flags )
    {
        local key=this.key(_q);
        if (key == null || _tx == null || _tx.Key != key || _tx.Receipt != _q.Receipt ||
            _tx.Role != _q.Role || _tx.Ticket.assets != _assets || _view == null || _flags == null ||
            _flags.getAsInt(key) != 0) return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local own=codec.forRole(_view,_q.Role);
        if (own == null || own.Id != "0" || _view.A.Opponent == _q.Opponent ||
            _view.B.Opponent == _q.Opponent) return null;
        local loot=this.new("scripts/coop_campaign_loot_qa");
        local current=loot.prepare(_assets,_q.Total,_q.Role);
        if (current == null || loot.show(current.original) != loot.show(_tx.Ticket.original) ||
            loot.show(current.share) != loot.show(_tx.Ticket.share)) return null;
        local after=loot.apply(current);
        if (after == null) return null;
        _flags.set(key,1);
        if (_flags.getAsInt(key) != 1)
        {
            loot.rollback(current);
            return null;
        }
        return { Key=key, Before=current.before, After=after, Share=current.share };
    }
};
