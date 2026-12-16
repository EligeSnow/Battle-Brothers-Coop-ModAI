// QA-only: choose at most one NPC not present in the first host snapshot.
this.coop_npc_visual_probe <- {
    Baseline = null,
    HostID = null,
    GuestID = null,
    Retired = false,
    Last = "0",

    function isNew( _rev )
    {
        if (typeof _rev != "string") return false;
        if (_rev.len() != this.Last.len()) return _rev.len() > this.Last.len();
        return _rev > this.Last;
    },

    function plan( _batch )
    {
        if (this.Retired || !this.isNew(_batch.Revision)) return null;
        if ("RetireID" in _batch)
            return this.HostID != null && _batch.RetireID == this.HostID
                ? { Kind = "retire" } : null;
        if (this.Baseline == null) return { Kind = "baseline", Batch = _batch };
        foreach (state in _batch.States)
        {
            if (this.HostID == null ? !(state.ID in this.Baseline) : state.ID == this.HostID)
                return { Kind = this.HostID == null ? "create" : "update", State = state };
        }
        // Do not infer death or choose a replacement if the tracked NPC disappears.
        return null;
    },

    function advance( _batch, _plan, _guestID = null )
    {
        if (!this.isNew(_batch.Revision) || _plan == null) return false;
        if (_plan.Kind == "baseline")
        {
            this.Baseline = {};
            foreach (state in _batch.States) this.Baseline[state.ID] <- true;
        }
        else if (_plan.Kind == "create")
        {
            if (this.HostID != null || _guestID == null) return false;
            this.HostID = _plan.State.ID;
            this.GuestID = _guestID;
        }
        else if (_plan.Kind == "retire")
        {
            if (this.Retired || !("RetireID" in _batch) || _batch.RetireID != this.HostID ||
                _guestID == null || _guestID != this.GuestID) return false;
            this.Retired = true;
        }
        else if (_plan.Kind != "update" || _plan.State.ID != this.HostID ||
                 _guestID != this.GuestID) return false;
        this.Last = _batch.Revision;
        return true;
    }
};
