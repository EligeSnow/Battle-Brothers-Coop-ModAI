// Apply only a receipt that the encounter controller already verified and
// delivered to BOTH engines. This does not decide the result or grant loot.
this.coop_retreat_exit <- {
    m = { Exited = null },

    function applyVerified( _query, _receipt, _tactical )
    {
        if (_query == null || _tactical == null || typeof _receipt != "string" ||
            _query.Actor == null) return "invalid";
        local a = _query.Actor;
        if (!a.isPlacedOnMap() || _tactical.Entities.isCombatFinished() ||
            _tactical.getNavigator().isTravelling(a))
            return "not-stable";
        local policy = this.new("scripts/coop_retreat_admission");
        local admission = policy.check(_query);
        if (admission.Why != "admitted" || admission.Receipt != _receipt)
            return "receipt-mismatch";
        // Full-team withdrawal needs a separate agreed campaign result.
        local remaining = false;
        foreach (row in _query.RosterRows)
        {
            if (row.Actor != null && row.Actor.getID() != a.getID() &&
                row.Actor.isAlive() && row.Actor.isPlacedOnMap())
            {
                remaining = true;
                break;
            }
        }
        if (!remaining) return "needs-shared-result";
        local id = _query.Battle + ":" + _query.Sender + ":" + _query.Slot;
        if (this.m.Exited == null) this.m.Exited = {};
        if (id in this.m.Exited) return "already-exited";
        local survivors = _tactical.getRetreatRoster();
        foreach (unit in survivors.getAll())
            if (unit.getID() == a.getID()) return "already-exited";

        // Removing the active fighter also advances exactly one turn. The
        // normal co-op turn gate must already recognize this receipt's epoch.
        local gate = _query.Gate, turns = _tactical.TurnSequenceBar;
        if (!gate.permitAdvance(a, _query.Epoch)) return "turn-blocked";

        // Do not call player.retreat(): that writes PlayerRetreated into the
        // engine-wide result even when the other company is staying.
        a.m.IsTurnDone = true;
        a.m.IsAbleToDie = false;
        survivors.add(a);
        a.removeFromMap();
        if (turns.getCurrentEntities().find(a) != null) turns.removeEntity(a);
        if (a.isPlacedOnMap() || !a.isAlive() || turns.getCurrentEntities().find(a) != null)
            throw "retreat-native-remove-failed";
        this.m.Exited[id] <- _receipt;
        return "exited";
    }
};
