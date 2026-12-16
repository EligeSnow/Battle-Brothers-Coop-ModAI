// An isolated campaign handoff: the normal host End Turn button grants
// precisely one native transition to the active guest fighter.
this.coop_campaign_handoff_qa <- {
    m = { Pressed = false, Intent = false, Revision = null, Ready = false,
        Permit = false, Opening = null, Failed = false },
    function update( _root, _plan, _active, _turnbar, _rows, _log, _warn )
    {
        if (!("OpeningOK" in _plan) || !_plan.OpeningOK ||
            "HandoffDone" in _plan || _active == null || this.m.Failed) return;
        try
        {
            local gate = _root.CoopTacticalOwnership;
            if (this.m.Opening == null)
            {
                if (gate.ownerOf(_active.getID()) != "party_A" || gate.m.LastEpoch != "1")
                    throw "handoff-host-opening";
                this.m.Opening = _active.getID();
                local self = this;
                _root.CoopQAEndTurnIntent <- function(actor) {
                    if (actor == null || actor.getID() != self.m.Opening || self.m.Intent ||
                        !gate.canLocalOrder(actor, actor, "1")) return false;
                    self.m.Intent = true;
                    _log("COOP_QA_CAMPAIGN_HANDOFF_QUEUED role=" + _plan.Role);
                    return true;
                };
            }
            if (_active.getID() != this.m.Opening)
            {
                if (!this.m.Permit || gate.m.AdvancePermitEpoch != null ||
                    gate.ownerOf(_active.getID()) != "party_B" ||
                    !gate.recordHostTurn(_active, "2"))
                    throw "handoff-next-owner";
                foreach (row in _rows)
                {
                    if (row.Company == "party_B" && row.Slot == 1 &&
                        row.Actor.getID() == _active.getID())
                    {
                        _plan.HandoffDone <- true;
                        delete _root.CoopQAEndTurnIntent;
                        _log("COOP_QA_CAMPAIGN_HANDOFF_APPLIED role=" + _plan.Role + " owner=party_B slot=1 epoch=2");
                        return;
                    }
                }
                throw "handoff-next-slot";
            }
            local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
            if (!manual && !this.m.Pressed)
            {
                this.m.Pressed = true;
                _log("COOP_QA_CAMPAIGN_HANDOFF_PRESSED role=" + _plan.Role);
                _turnbar.onNextTurnButtonPressed();
                _turnbar.onNextTurnButtonPressed();
            }
            local wire = "NPSB1;rev=0;TACTICAL_CAMPAIGN_HANDOFF1;seed=" + _root.coopNativeSessionSeed() +
                ";battle=" + _plan.Battle + ";from=party_A:1;to=party_B:1;epoch=1";
            if (_plan.Role == "party_A")
            {
                if (this.m.Revision == null)
                {
                    if (!this.m.Intent) return;
                    local reply = _root.coopNativePublishNpcEntityStream(wire);
                    if (reply.slice(0,7) == "QUEUED:") this.m.Revision = reply.slice(7);
                    return;
                }
                this.m.Ready = _root.coopNativeNpcEntityStreamAckedRevision() == this.m.Revision;
            }
            else if (!this.m.Ready)
            {
                local doc = _root.coopNativeNextNpcEntityStream();
                if (doc == "UNAVAILABLE") return;
                if (doc != wire || !gate.canRemoteOrder(_active, _active, "1"))
                    throw "handoff-host-order";
                this.m.Ready = true;
            }
            if (!this.m.Ready) return;
            if (!this.m.Permit)
            {
                if (!gate.permitAdvance(_active, "1")) throw "handoff-permit";
                this.m.Permit = true;
            }
            if (gate.m.AdvancePermitEpoch != null) _turnbar.initNextTurn();
        }
        catch(e)
        {
            this.m.Failed = true;
            _warn("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
        }
    }
};
