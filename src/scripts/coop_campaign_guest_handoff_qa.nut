// Second owned turn in a bounded QA battle: guest melee ends turn so the
// guest ranged brother can fire. Both replicas use the normal end-turn seam.
this.coop_campaign_guest_handoff_qa <- {
    m = { Opening=null, Intent=false, Pressed=false, Sent=false,
        Verified=false, Revision=null, Ready=false, Permit=false, Failed=false },
    function update( _root, _plan, _active, _turnbar, _rows, _log, _warn )
    {
        if (!("RangedHandoffNeeded" in _plan) || "RangedHandoffDone" in _plan ||
            _active == null || this.m.Failed) return;
        try
        {
            local gate = _root.CoopTacticalOwnership;
            if (this.m.Opening == null)
            {
                if (gate.ownerOf(_active.getID()) != "party_B" || gate.m.LastEpoch != "3")
                    throw "ranged-handoff-opening";
                this.m.Opening = _active.getID();
                local self = this;
                _root.CoopQAEndTurnIntent <- function(actor) {
                    if (actor == null || actor.getID() != self.m.Opening || self.m.Intent ||
                        !gate.canLocalOrder(actor, actor, "3")) return false;
                    self.m.Intent = true;
                    _log("COOP_QA_CAMPAIGN_RANGED_HANDOFF_QUEUED role=" + _plan.Role);
                    return true;
                };
            }
            if (_active.getID() != this.m.Opening)
            {
                if (!this.m.Permit || gate.m.AdvancePermitEpoch != null ||
                    gate.ownerOf(_active.getID()) != "party_B" || !gate.recordHostTurn(_active, "4"))
                    throw "ranged-handoff-next-owner";
                foreach (row in _rows)
                {
                    if (row.Company == "party_B" && row.Slot == 3 && row.Actor.getID() == _active.getID())
                    {
                        _plan.RangedHandoffDone <- true;
                        delete _root.CoopQAEndTurnIntent;
                        _log("COOP_QA_CAMPAIGN_RANGED_HANDOFF_APPLIED role=" + _plan.Role + " slot=3 epoch=4");
                        return;
                    }
                }
                throw "ranged-handoff-next-slot";
            }
            local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
            if (!manual && !this.m.Pressed)
            {
                this.m.Pressed = true;
                _log("COOP_QA_CAMPAIGN_RANGED_HANDOFF_PRESSED role=" + _plan.Role);
                _turnbar.onNextTurnButtonPressed();
                _turnbar.onNextTurnButtonPressed();
            }
            local wire = "NPSB1;rev=0;TACTICAL_GUEST_HANDOFF1;seed=" + _root.coopNativeSessionSeed() +
                ";battle=" + _plan.Battle + ";from=party_B:1;to=party_B:3;epoch=3";
            local request = "TA1;seed=" + _root.coopNativeSessionSeed() + ";battle=" + _plan.Battle +
                ";epoch=3;company=party_B;slot=1;nonce=5;kind=end-turn";
            if (_plan.Role == "party_A")
            {
                if (!this.m.Verified)
                {
                    local arrived = _root.coopNativeTakeGuestTactical();
                    if (arrived == "UNAVAILABLE") return;
                    if (arrived != request || !gate.canRemoteOrder(_active,_active,"3"))
                        throw "ranged-handoff-guest-request";
                    this.m.Verified = true;
                    _log("COOP_QA_CAMPAIGN_RANGED_HANDOFF_ACCEPTED");
                }
                if (this.m.Revision == null)
                {
                    local reply = _root.coopNativePublishNpcEntityStream(wire);
                    if (reply.slice(0,7) == "QUEUED:") this.m.Revision = reply.slice(7);
                    return;
                }
                this.m.Ready = _root.coopNativeNpcEntityStreamAckedRevision() == this.m.Revision;
            }
            else if (!this.m.Ready)
            {
                if (!this.m.Sent)
                {
                    if (!this.m.Intent) return;
                    if (_root.coopNativePublishGuestTactical(request) != "QUEUED") return;
                    this.m.Sent = true;
                    return;
                }
                local doc = _root.coopNativeNextNpcEntityStream();
                if (doc == "UNAVAILABLE") return;
                if (doc != wire || !gate.canLocalOrder(_active,_active,"3"))
                    throw "ranged-handoff-host-order";
                this.m.Ready = true;
            }
            if (!this.m.Ready) return;
            if (!this.m.Permit)
            {
                if (!gate.permitAdvance(_active, "3")) throw "ranged-handoff-permit";
                this.m.Permit = true;
            }
            if (gate.m.AdvancePermitEpoch != null) _turnbar.initNextTurn(true);
        }
        catch(e)
        {
            this.m.Failed = true;
            _warn("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
        }
    }
};
