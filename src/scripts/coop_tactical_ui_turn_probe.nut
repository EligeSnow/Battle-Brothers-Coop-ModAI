// Isolated scenario only. One guest-owned end-turn request is admitted by the host over the
// existing authenticated QA channel and replayed once on each client.
this.coop_tactical_opening_probe <- {
    Gate = null,
    IntentEpoch = null,
    PressedEpoch = null,
    Window = null,
    Accepted = null,
    GuestSent = false,
    Slots = null,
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
        this.Slots = {};
        foreach (i,row in rows)
        {
            local actor = row.Actor;
            local company = i == 1 ? "party_B" : "party_A";
            this.Slots[actor.getID()] <- i+1;
            if (!this.Gate.bindActor(actor, company)) throw "opening-actor-bind";
            if (actor.getID() == _active.getID()) { key = i+1; owner = company; }
            body += ";" + (i+1) + "," + company + "," + row.X + "," + row.Y +
                "," + actor.getHitpoints() + "," + actor.getActionPoints();
        }
        if (key == 0 || !this.Gate.recordHostTurn(_active, this.Epoch))
            throw "opening-active-actor";
        this.Slot = key;
        this.OpeningActor = _active.getID();
        if (!this.Window.recordTurn(this.Epoch, key, owner)) throw "window-open-turn";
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
            ";battle=" + this.Battle + ";epoch=" + this.Epoch + ";slot=" + this.Slot + ";nonce=1;kind=end-turn";
    },

    function applyAdvance( _active, _advance, _log )
    {
        if (_active == null) return;
        if (_active.getID() != this.OpeningActor)
        {
            local first = this.Epoch == "1";
            local next = first ? "2" : "3";
            if (!this.PermitIssued || this.Gate.m.AdvancePermitEpoch != null ||
                !this.Gate.recordHostTurn(_active, next)) throw "advance-transition-not-certified";
            local actorID = _active.getID();
            if (!(actorID in this.Slots)) throw "fixture-next-actor-not-a-player";
            local slot = this.Slots[actorID];
            if (this.Role == "party_A")
            {
                if (this.Window.commit(this.Accepted, next, slot) != "COMMITTED")
                    throw "action-commit-failed";
                _log((first ? "COOP_QA_TACTICAL_GUEST_COMMITTED" : "COOP_QA_TACTICAL_HOST_COMMITTED") +
                    " epoch=" + next + " nonce=1");
            }
            local tile = _active.getTile();
            if (tile == null) throw "advance-next-tile-unavailable";
            local owner = this.Gate.ownerOf(actorID);
            _log("COOP_QA_TACTICAL_ADVANCE_APPLIED epoch=" + next + " role=" + this.Role +
                " owner=" + (owner == null ? "ai" : owner) +
                " x=" + tile.SquareCoords.X + " y=" + tile.SquareCoords.Y +
                " hp=" + _active.getHitpoints() + " ap=" + _active.getActionPoints());
            if (!first)
            {
                this.Done = true;
                return;
            }
            if (owner != "party_A" || !this.Window.recordTurn(next, slot, owner))
                throw "fixture-expected-host-second-turn";
            this.Epoch = next;
            this.Slot = slot;
            this.OpeningActor = actorID;
            this.Accepted = null;
            this.ActionSent = false;
            this.ActionRevision = null;
            this.ActionPending = false;
            this.PermitIssued = false;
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

    function requestEndTurn( _actor, _log )
    {
        if (this.Gate == null || _actor == null || _actor.getID() != this.OpeningActor ||
            !this.Gate.canLocalOrder(_actor, _actor, this.Epoch) || this.IntentEpoch == this.Epoch)
            return false;
        this.IntentEpoch = this.Epoch;
        _log("COOP_QA_UI_END_TURN_QUEUED role=" + this.Role + " epoch=" + this.Epoch);
        return true;
    },

    function update( root, _actors, _active, _gate, _window, _parser, _log, _warn, _advance, _press )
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
                root.CoopQAEndTurnIntent <- function(actor) {
                    return this.requestEndTurn(actor, _log);
                }.bindenv(this);
                _log("COOP_QA_TACTICAL_OPENING_LOCAL " + this.Document);
            }
            if (this.PressedEpoch != this.Epoch &&
                (this.Epoch == "2" || (this.Role == "party_A" ? this.Acked : this.SeenOpening)))
            {
                this.PressedEpoch = this.Epoch;
                _log("COOP_QA_UI_END_TURN_PRESSED role=" + this.Role + " epoch=" + this.Epoch);
                _press();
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
                if (this.Acked && this.Accepted == null && this.Epoch == "1")
                {
                    local request = root.coopNativeTakeGuestTactical();
                    if (request != "UNAVAILABLE")
                    {
                        if (_active == null || !this.Gate.canRemoteOrder(_active, _active, this.Epoch) ||
                            request != this.Window.encode(this.Epoch, this.Slot, "party_B", "1") ||
                            this.Window.admit("party_B", request) != "PREPARED")
                            throw "guest-end-turn-rejected";
                        this.Accepted = request;
                        _log("COOP_QA_TACTICAL_GUEST_ACCEPTED epoch=1 nonce=1");
                    }
                }
                if (this.Acked && this.Accepted == null && this.Epoch == "2" && this.IntentEpoch == this.Epoch)
                {
                    if (_active == null || !this.Gate.canLocalOrder(_active, _active, this.Epoch))
                        throw "fixture-host-not-active-owner";
                    local request = this.Window.encode(this.Epoch, this.Slot, "party_A", "1");
                    if (this.Window.admit("party_A", request) != "PREPARED")
                        throw "fixture-host-end-turn-rejected";
                    this.Accepted = request;
                    _log("COOP_QA_TACTICAL_HOST_ACCEPTED epoch=2 nonce=1");
                }
                if (this.Accepted != null && !this.ActionSent)
                {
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
                if (this.SeenOpening && !this.GuestSent && this.IntentEpoch == this.Epoch)
                {
                    if (_active == null || !this.Gate.canLocalOrder(_active, _active, this.Epoch))
                        throw "guest-not-active-owner";
                    local request = this.Window.encode(this.Epoch, this.Slot, "party_B", "1");
                    if (request == null) throw "guest-request-encode";
                    if (root.coopNativePublishGuestTactical(request) == "QUEUED")
                    {
                        if (root.coopNativePublishGuestTactical(request) != "QUEUED")
                            throw "guest-duplicate-publish-failed";
                        this.GuestSent = true;
                        _log("COOP_QA_TACTICAL_GUEST_SENT epoch=1 nonce=1");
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
                        if (remote != this.action(root) || _active == null ||
                            _active.getID() != this.OpeningActor || !this.GuestSent ||
                            (this.Epoch == "1" ? !this.Gate.isLocalOwner(_active) :
                                !this.Gate.isRemoteOwner(_active)))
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
