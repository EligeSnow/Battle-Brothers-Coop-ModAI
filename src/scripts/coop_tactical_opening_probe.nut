// Isolated tactical fixture: authenticate the opening turn across two
// scenario instances, without executing actions or using campaign rosters.
this.coop_tactical_opening_probe <- {
    Gate = null,
    Epoch = "1",
    Battle = "309001",
    Document = null,
    Published = false,
    Acked = false,
    Done = false,
    TransportRevision = null,
    Role = null,

    function capture( _actors, _root, _active, _log )
    {
        if (!_active.isAlive() || !_active.isPlayerControlled())
            throw "expected-opening-player-turn";
        local rows = [];
        foreach (actor in _actors)
        {
            local tile = actor.getTile();
            if (tile == null) throw "opening-actor-no-tile";
            rows.push({ Actor = actor, X = tile.SquareCoords.X, Y = tile.SquareCoords.Y });
        }
        if (rows.len() != 3) throw "opening-roster-count";
        rows.sort(function(a,b) { return a.X != b.X ? a.X - b.X : a.Y - b.Y; });
        local key = 0, owner = "", body = "";
        foreach (i,row in rows)
        {
            local actor = row.Actor;
            local company = i == 1 ? "party_B" : "party_A";
            if (!this.Gate.bindActor(actor, company)) throw "opening-actor-bind";
            if (actor.getID() == _active.getID()) { key = i+1; owner = company; }
            body += ";" + (i+1) + "," + company + "," + row.X + "," + row.Y +
                "," + actor.getHitpoints() + "," + actor.getActionPoints();
        }
        if (key == 0 || !this.Gate.recordHostTurn(_active, this.Epoch))
            throw "opening-active-actor";
        local allowed = this.Gate.canLocalInput(_active, _active);
        if (allowed != (owner == this.Role)) throw "opening-ownership-disagreement";
        _log("COOP_QA_TACTICAL_OPENING_OWNERSHIP role=" + this.Role +
            " owner=" + owner + " slot=" + key + " allowed=" + allowed);
        return "NPSB1;rev=0;TACTICAL1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + key +
            ";count=" + rows.len() + body;
    },

    function update( root, _actors, _active, _gate, _log, _warn )
    {
        if (this.Done) return;
        try
        {
            root.coopNativeWorldSnapshot();
            if (this.Document == null)
            {
                if (_active == null) return;
                this.Role = root.coopNativeLocalPartyId();
                this.Gate = _gate;
                if (!this.Gate.configure(this.Role, this.Battle)) throw "opening-gate-config";
                this.Document = this.capture(_actors, root, _active, _log);
                root.CoopTacticalOwnership <- this.Gate;
                _log("COOP_QA_TACTICAL_OPENING_LOCAL " + this.Document);
            }
            if (this.Role == "party_A")
            {
                if (!this.Published && root.coopNativeSessionState() == "HOST_JOINED")
                {
                    local reply = root.coopNativePublishNpcEntityStream(this.Document);
                    if (reply.slice(0,7) == "QUEUED:")
                    {
                        this.TransportRevision = reply.slice(7);
                        this.Published = true;
                        _log("COOP_QA_TACTICAL_OPENING_SENT epoch=" + this.Epoch);
                    }
                }
                if (this.Published && root.coopNativeNpcEntityStreamAckedRevision() == this.TransportRevision)
                {
                    this.Done = true;
                    _log("COOP_QA_TACTICAL_OPENING_ACK epoch=" + this.Epoch);
                }
            }
            else if (this.Role == "party_B")
            {
                local remote = root.coopNativeNextNpcEntityStream();
                if (remote != "UNAVAILABLE")
                {
                    if (remote != this.Document) throw "opening-host-witness-mismatch";
                    this.Done = true;
                    _log("COOP_QA_TACTICAL_OPENING_MATCHED epoch=" + this.Epoch);
                }
            }
        }
        catch (e)
        {
            this.Done = true;
            _warn("COOP_QA_TACTICAL_OPENING_FAILED " + e);
        }
    }
};
