// QA-only visual replay for NPCs proven identical at the initial barrier.
// It never creates or removes a party and never changes the local player.
this.coop_npc_move_probe <- {
    m = { Bound = null, Bootstrapped = false },

    function bootstrap( _manifest, _plan )
    {
        if (this.m.Bootstrapped || _manifest == null || _plan == null ||
            _plan.Create.len() != 0 || _plan.Move.len() != 0 ||
            _plan.Death.len() != 0 || _plan.Conflict.len() != 0) return false;
        local records = _manifest.captureLocal();
        if (records == null) return false;
        local bound = {};
        foreach (record in records) bound[record.ID] <- true;
        this.m.Bound = bound;
        this.m.Bootstrapped = true;
        return true;
    },

    function applyVerifiedMoves( _plan )
    {
        if (!this.m.Bootstrapped || _plan == null) return null;
        local pending = [];
        local skipped = 0;
        foreach (move in _plan.Move)
        {
            local host = move.Host;
            local localBefore = move.Local;
            if (!(host.ID in this.m.Bound) ||
                host.ID != localBefore.ID ||
                host.Faction != localBefore.Faction ||
                host.Troops != localBefore.Troops ||
                !this.World.isValidTile(host.X, host.Y))
            {
                skipped++;
                continue;
            }
            local unit = this.World.getEntityByID(host.ID);
            if (unit == null || !unit.isAlive() || unit.m.IsPlayer ||
                unit.getFaction() != host.Faction ||
                unit.getTroops().len() != host.Troops)
            {
                skipped++;
                continue;
            }
            local tile = unit.getTile();
            if (tile == null || tile.Coords.X != localBefore.X ||
                tile.Coords.Y != localBefore.Y)
            {
                skipped++;
                continue;
            }
            pending.push({ Unit = unit, Tile = this.World.getTile(host.X, host.Y) });
        }
        foreach (entry in pending)
        {
            entry.Unit.setDestination(null);
            entry.Unit.setPath(null);
            entry.Unit.setPos(entry.Tile.Pos);
        }
        return { Moved = pending.len(), Skipped = skipped };
    }
};
