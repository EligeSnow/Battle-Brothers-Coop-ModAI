// Isolated tactical fixture: request and replay a single legal guest-owned move through
// the exact navigator on two clients, without campaign saves.
this.coop_tactical_opening_probe <- {
    Gate = null,
    Window = null,
    Accepted = null,
    GuestSent = false,
    Requested = false,
    Pressed = false,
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
            local company = i == 1 ? "party_B" : "party_A";
            if (!this.Gate.bindActor(actor, company)) throw "opening-actor-bind";
            if (actor.getID() == _active.getID()) { key = i+1; owner = company; }
            body += ";" + (i+1) + "," + company + "," + row.X + "," + row.Y +
                "," + actor.getHitpoints() + "," + actor.getActionPoints();
        }
        if (key == 0 || !this.Gate.recordHostTurn(_active, this.Epoch))
            throw "opening-active-actor";
        this.OpeningActor = _active.getID();
        this.Slot = key;
        if (!this.Window.recordTurn(this.Epoch, key, owner)) throw "window-open-turn";
        local allowed = this.Gate.canLocalInput(_active, _active);
        if (allowed != (owner == this.Role)) throw "opening-ownership-disagreement";
        _log("COOP_QA_TACTICAL_OPENING_OWNERSHIP role=" + this.Role +
            " owner=" + owner + " slot=" + key + " allowed=" + allowed);
        return "NPSB1;rev=0;TACTICAL1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + key +
            ";count=" + rows.len() + body;
    },

    function moveWitness( _root )
    {
        return "NPSB1;rev=0;TACTICAL_MOVE1;seed=" + _root.coopNativeSessionSeed() +
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + this.Slot +
            ";x=" + this.Move.X + ";y=" + this.Move.Y + ";ap=" + this.Move.AP + ";nonce=1";
    },

    function prepareMove( _root, _active, _plan )
    {
        if (_active == null || _active.getID() != this.OpeningActor)
            throw "move-active-actor-mismatch";
        local plan = _plan(_active);
        if (plan == null) throw "move-no-affordable-neighbour";
        local target = plan.SquareCoords;
        local from = _active.getTile().SquareCoords;
        this.Move = { Tile = plan, X = target.X, Y = target.Y, FromX = from.X, FromY = from.Y,
            AP = _active.getActionPoints(), Fatigue = _active.getFatigue() };
        return this.moveWitness(_root);
    },

    function applyMove( _active, _travel, _log )
    {
        if (_active == null || _active.getID() != this.OpeningActor || !_active.isAlive())
            throw "move-actor-changed";
        this.MoveTicks++;
        if (this.MoveTicks > 1200) throw "move-transition-timeout";
        local stillTravelling = _travel(_active);
        if (stillTravelling) return;
        local square = _active.getTile().SquareCoords;
        if (square.X != this.Move.X || square.Y != this.Move.Y)
            throw "move-finished-at-wrong-tile";
        local ap = _active.getActionPoints();
        local fatigue = _active.getFatigue();
        if (ap >= this.Move.AP || fatigue <= this.Move.Fatigue)
            throw "move-no-cost-applied";
        if (this.Role == "party_A")
        {
            if (this.Window.commitMove(this.Accepted, this.Epoch, this.Slot, square.X, square.Y,
                    ap, fatigue) != "COMMITTED") throw "move-host-commit-failed";
            _log("COOP_QA_TACTICAL_GUEST_MOVE_COMMITTED epoch=1 nonce=1");
        }
        this.Done = true;
        _log("COOP_QA_TACTICAL_MOVE_APPLIED epoch=1 role=" + this.Role +
            " fromX=" + this.Move.FromX + " fromY=" + this.Move.FromY +
            " x=" + square.X + " y=" + square.Y +
            " apBefore=" + this.Move.AP + " apAfter=" + ap +
            " fatigueBefore=" + this.Move.Fatigue + " fatigueAfter=" + fatigue);
    },

    function requestMove( _actor, _tile, _log )
    {
        if (this.Requested || this.Move == null || _actor == null ||
            _actor.getID() != this.OpeningActor || _tile == null ||
            _tile.SquareCoords.X != this.Move.X || _tile.SquareCoords.Y != this.Move.Y ||
            !this.Gate.canLocalOrder(_actor, _actor, this.Epoch)) return false;
        this.Requested = true;
        _log("COOP_QA_UI_MOVE_QUEUED role=" + this.Role + " epoch=1");
        return true;
    },

    function confirmMove( root, _active, _plan, _confirm, _log )
    {
        if (this.Pressed) return;
        this.Pressed = true;
        if (this.Move == null) this.prepareMove(root, _active, _plan);
        _log("COOP_QA_UI_MOVE_PRESSED role=" + this.Role + " epoch=1");
        _confirm(_active, this.Move.Tile);
        _confirm(_active, this.Move.Tile);
    },

    function update( root, _actors, _active, _gate, _log, _warn, _plan, _travel, _window, _parser, _confirm )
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
                this.Window = _window;
                if (!this.Gate.configure(this.Role, this.Battle) ||
                    !this.Window.configure(_parser, "" + root.coopNativeSessionSeed(), this.Battle))
                    throw "opening-gate-config";
                this.Document = this.capture(_actors, root, _active, _log);
                root.CoopTacticalOwnership <- this.Gate;
                root.CoopQAMoveIntent <- function(actor,tile) {
                    return this.requestMove(actor,tile,_log);
                }.bindenv(this);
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
                if (this.Acked) this.confirmMove(root,_active,_plan,_confirm,_log);
                if (this.Acked && this.Accepted == null)
                {
                    local request = root.coopNativeTakeGuestTactical();
                    if (request != "UNAVAILABLE")
                    {
                        if (_active == null || !this.Gate.canRemoteOrder(_active, _active, this.Epoch))
                            throw "move-guest-not-active-owner";
                        this.prepareMove(root, _active, _plan);
                        local expected = this.Window.encode(this.Epoch, this.Slot, "party_B", "1", this.Move);
                        if (request != expected || this.Window.admit("party_B", request) != "PREPARED")
                            throw "guest-move-rejected";
                        this.Accepted = request;
                        _log("COOP_QA_TACTICAL_GUEST_MOVE_ACCEPTED epoch=1 nonce=1");
                    }
                }
                if (this.Accepted != null && !this.MoveSent)
                {
                    local doc = this.moveWitness(root);
                    local reply = root.coopNativePublishNpcEntityStream(doc);
                    if (reply.slice(0,7) == "QUEUED:")
                    {
                        this.MoveSent = true;
                        this.MoveRevision = reply.slice(7);
                        _log("COOP_QA_TACTICAL_MOVE_SENT epoch=1 x=" + this.Move.X + " y=" + this.Move.Y);
                    }
                }
                if (this.MoveSent && root.coopNativeNpcEntityStreamAckedRevision() == this.MoveRevision)
                    this.MoveReady = true;
            }
            else if (this.Role == "party_B" && !this.MoveReady)
            {
                if (this.SeenOpening) this.confirmMove(root,_active,_plan,_confirm,_log);
                if (this.SeenOpening && !this.GuestSent && this.Requested)
                {
                    if (_active == null || !this.Gate.canLocalOrder(_active, _active, this.Epoch))
                        throw "move-guest-cannot-request";
                    if (this.Move == null) this.prepareMove(root, _active, _plan);
                    local req = this.Window.encode(this.Epoch, this.Slot, "party_B", "1", this.Move);
                    if (req == null) throw "move-request-invalid";
                    if (root.coopNativePublishGuestTactical(req) == "QUEUED")
                    {
                        if (root.coopNativePublishGuestTactical(req) != "QUEUED")
                            throw "move-request-retry-failed";
                        this.GuestSent = true;
                        _log("COOP_QA_TACTICAL_GUEST_MOVE_SENT epoch=1 nonce=1");
                    }
                }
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
                        if (_active == null || !this.Gate.isLocalOwner(_active) ||
                            !this.GuestSent || remote != this.moveWitness(root))
                            throw "move-witness-rejected";
                        this.MoveReady = true;
                        _log("COOP_QA_TACTICAL_MOVE_RECEIVED epoch=1 x=" + this.Move.X + " y=" + this.Move.Y);
                    }
                }
            }
            if (this.MoveReady) this.applyMove(_active, _travel, _log);
        }
        catch (e)
        {
            this.Done = true;
            _warn("COOP_QA_TACTICAL_OPENING_FAILED " + e);
        }
    }
};
