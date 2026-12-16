// Isolated tactical fixture: replay a single legal host-owned skill through
// the exact vanilla skill API on two clients, without campaign saves.
this.coop_tactical_opening_probe <- {
    Gate = null,
    Epoch = "1",
    Battle = "309001",
    Document = null,
    Published = false,
    Acked = false,
    Done = false,
    SeenOpening = false,
    Move = null,
    MoveSent = false,
    MoveRevision = null,
    MoveReady = false,
    MoveTicks = 0,
    OpeningActor = null,
    Slot = null,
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
            local company = i == 1 ? "party_A" : "party_B";
            if (!this.Gate.bindActor(actor, company)) throw "opening-actor-bind";
            if (actor.getID() == _active.getID()) { key = i+1; owner = company; }
            body += ";" + (i+1) + "," + company + "," + row.X + "," + row.Y +
                "," + actor.getHitpoints() + "," + actor.getActionPoints();
        }
        if (key == 0 || !this.Gate.recordHostTurn(_active, this.Epoch))
            throw "opening-active-actor";
        this.OpeningActor = _active.getID();
        this.Slot = key;
        local allowed = this.Gate.canLocalInput(_active, _active);
        if (allowed != (owner == this.Role)) throw "opening-ownership-disagreement";
        _log("COOP_QA_TACTICAL_OPENING_OWNERSHIP role=" + this.Role +
            " owner=" + owner + " slot=" + key + " allowed=" + allowed);
        return "NPSB1;rev=0;TACTICAL1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + key +
            ";count=" + rows.len() + body;
    },

    function prepareAttack( _root, _active, _plan )
    {
        if (_active == null || _active.getID() != this.OpeningActor)
            throw "attack-actor-mismatch";
        local plan = _plan(_active);
        if (plan == null) throw "attack-skill-not-usable";
        this.Move = plan;
        return "NPSB1;rev=0;TACTICAL_ATTACK1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + this.Slot +
            ";skill=actives.thrust;roll=BBATTACKQA3;x=" + plan.X + ";y=" + plan.Y +
            ";ap=" + plan.AP + ";fat=" + plan.Fatigue + ";hp=" + plan.HP +
            ";head=" + plan.Head + ";body=" + plan.Body;
    },

    function applyAttack( _active, _execute, _log )
    {
        if (_active == null || _active.getID() != this.OpeningActor || !_active.isAlive())
            throw "attack-active-changed";
        this.Done = true;
        local after = _execute(_active, this.Move);
        if (after == null || after.AP >= this.Move.AP || after.Fatigue <= this.Move.Fatigue)
            throw "attack-did-not-charge-action";
        _log("COOP_QA_TACTICAL_ATTACK_APPLIED epoch=1 role=" + this.Role +
            " x=" + this.Move.X + " y=" + this.Move.Y +
            " apBefore=" + this.Move.AP + " apAfter=" + after.AP +
            " fatigueBefore=" + this.Move.Fatigue + " fatigueAfter=" + after.Fatigue +
            " hpBefore=" + this.Move.HP + " hpAfter=" + after.HP +
            " headBefore=" + this.Move.Head + " headAfter=" + after.Head +
            " bodyBefore=" + this.Move.Body + " bodyAfter=" + after.Body);
    },

    function update( root, _actors, _active, _gate, _log, _warn, _plan, _execute )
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
                if (this.Acked && !this.MoveSent)
                {
                    if (_active == null || !this.Gate.canLocalOrder(_active, _active, this.Epoch))
                        throw "attack-host-not-active-owner";
                    local doc = this.prepareAttack(root, _active, _plan);
                    local reply = root.coopNativePublishNpcEntityStream(doc);
                    if (reply.slice(0,7) == "QUEUED:")
                    {
                        this.MoveSent = true;
                        this.MoveRevision = reply.slice(7);
                        _log("COOP_QA_TACTICAL_ATTACK_SENT epoch=1 x=" + this.Move.X + " y=" + this.Move.Y);
                    }
                }
                if (this.MoveSent && root.coopNativeNpcEntityStreamAckedRevision() == this.MoveRevision)
                    this.MoveReady = true;
            }
            else if (this.Role == "party_B" && !this.MoveReady)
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
                        if (_active == null || !this.Gate.isRemoteOwner(_active) ||
                            remote != this.prepareAttack(root, _active, _plan))
                            throw "attack-witness-rejected";
                        this.MoveReady = true;
                        _log("COOP_QA_TACTICAL_ATTACK_RECEIVED epoch=1 x=" + this.Move.X + " y=" + this.Move.Y);
                    }
                }
            }
            if (this.MoveReady) this.applyAttack(_active, _execute, _log);
        }
        catch (e)
        {
            this.Done = true;
            _warn("COOP_QA_TACTICAL_OPENING_FAILED " + e);
        }
    }
};
