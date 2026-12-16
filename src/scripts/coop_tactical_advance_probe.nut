// Isolated scenario only. One host-owned end-turn command is sent over the
// existing authenticated QA channel and replayed once on each client.
this.coop_tactical_opening_probe <- {
    Gate = null,
    Epoch = "1",
    Battle = "309001",
    Document = null,
    Published = false,
    Acked = false,
    SeenOpening = false,
    ActionSent = false,
    ActionRevision = null,
    ActionPending = false,
    PermitIssued = false,
    Done = false,
    TransportRevision = null,
    OpeningActor = null,
    Slot = null,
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
            local company = i == 1 ? "party_A" : "party_B";
            if (!this.Gate.bindActor(actor, company)) throw "opening-actor-bind";
            if (actor.getID() == _active.getID()) { key = i+1; owner = company; }
            body += ";" + (i+1) + "," + company + "," + row.X + "," + row.Y +
                "," + actor.getHitpoints() + "," + actor.getActionPoints();
        }
        if (key == 0 || !this.Gate.recordHostTurn(_active, this.Epoch))
            throw "opening-active-actor";
        this.Slot = key;
        this.OpeningActor = _active.getID();
        local allowed = this.Gate.canLocalInput(_active, _active);
        if (allowed != (owner == this.Role)) throw "opening-ownership-disagreement";
        _log("COOP_QA_TACTICAL_OPENING_OWNERSHIP role=" + this.Role +
            " owner=" + owner + " slot=" + key + " allowed=" + allowed);
        return "NPSB1;rev=0;TACTICAL1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + key +
            ";count=" + rows.len() + body;
    },

    function action( _root )
    {
        return "NPSB1;rev=0;TACTICAL_ADV1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + this.Slot + ";kind=end-turn";
    },

    function applyAdvance( _active, _advance, _log )
    {
        if (_active == null) return;
        if (_active.getID() != this.OpeningActor)
        {
            if (!this.PermitIssued || this.Gate.m.AdvancePermitEpoch != null ||
                !this.Gate.recordHostTurn(_active, "2")) throw "advance-transition-not-certified";
            local tile = _active.getTile();
            if (tile == null) throw "advance-next-tile-unavailable";
            local owner = this.Gate.ownerOf(_active.getID());
            _log("COOP_QA_TACTICAL_ADVANCE_APPLIED epoch=2 role=" + this.Role +
                " owner=" + (owner == null ? "ai" : owner) +
                " x=" + tile.SquareCoords.X + " y=" + tile.SquareCoords.Y +
                " hp=" + _active.getHitpoints() + " ap=" + _active.getActionPoints());
            this.Done = true;
            return;
        }
        if (!this.PermitIssued)
        {
            if (!this.Gate.permitAdvance(_active, this.Epoch)) throw "advance-permit-denied";
            this.PermitIssued = true;
        }
        // While locked, the engine can reject a request without consuming
        // the permit. Once consumed, wait for the real actor transition.
        if (this.Gate.m.AdvancePermitEpoch != null) _advance();
    },

    function update( root, _actors, _active, _gate, _log, _warn, _advance )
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
                if (!this.Acked && this.Published && root.coopNativeNpcEntityStreamAckedRevision() == this.TransportRevision)
                {
                    this.Acked = true;
                    _log("COOP_QA_TACTICAL_OPENING_ACK epoch=" + this.Epoch);
                }
                if (this.Acked && !this.ActionSent)
                {
                    if (_active == null || !this.Gate.canLocalOrder(_active, _active, this.Epoch))
                        throw "advance-host-is-not-active-owner";
                    local reply = root.coopNativePublishNpcEntityStream(this.action(root));
                    if (reply.slice(0,7) == "QUEUED:")
                    {
                        this.ActionSent = true;
                        this.ActionRevision = reply.slice(7);
                        _log("COOP_QA_TACTICAL_ADVANCE_SENT epoch=" + this.Epoch);
                    }
                }
                if (this.ActionSent && root.coopNativeNpcEntityStreamAckedRevision() == this.ActionRevision)
                    this.ActionPending = true;
            }
            else if (this.Role == "party_B" && !this.ActionPending)
            {
                local remote = root.coopNativeNextNpcEntityStream();
                if (remote != "UNAVAILABLE")
                {
                    if (!this.SeenOpening)
                    {
                        if (remote != this.Document) throw "opening-host-witness-mismatch";
                        this.SeenOpening = true;
                        _log("COOP_QA_TACTICAL_OPENING_MATCHED epoch=" + this.Epoch);
                    }
                    else
                    {
                        if (remote != this.action(root) || _active == null ||
                            _active.getID() != this.OpeningActor || !this.Gate.isRemoteOwner(_active))
                            throw "advance-host-action-mismatch";
                        this.ActionPending = true;
                        _log("COOP_QA_TACTICAL_ADVANCE_RECEIVED epoch=" + this.Epoch);
                    }
                }
            }
            if (this.ActionPending) this.applyAdvance(_active, _advance, _log);
        }
        catch (e)
        {
            this.Done = true;
            _warn("COOP_QA_TACTICAL_OPENING_FAILED " + e);
        }
    }
};
