// Narrow two-client campaign movement fixture. Both engines validate the
// approved one-tile route and apply their own vanilla navigation costs.
this.coop_campaign_host_step_qa <- {
    m = { Selected = null, Intent = false, Probe = false, Revision = null,
        Ready = false, Started = false, Failed = false, From = null,
        AP = null, Fatigue = null, StartedAt = null,
        Settlement = null, SettlementAt = null },
    function destination( _Tactical, _Const, _actor )
    {
        if (_actor.getCurrentProperties().IsRooted) return null;
        local from = _actor.getTile(), nav = _Tactical.getNavigator();
        if (from == null) return null;
        for (local i = 0; i < 6; i = ++i)
        {
            if (!from.hasNextTile(i)) continue;
            local tile = from.getNextTile(i);
            if (tile == null || !tile.IsEmpty || !tile.IsDiscovered ||
                tile.SquareCoords.X != 10 || tile.SquareCoords.Y != 14 ||
                tile.Type == _Const.Tactical.TerrainType.Impassable) continue;
            local settings = nav.createSettings();
            settings.ActionPointCosts = _actor.getActionPointCosts();
            settings.FatigueCosts = _actor.getFatigueCosts();
            settings.FatigueCostFactor = _Const.Movement.FatigueCostFactor;
            settings.ActionPointCostPerLevel = _actor.getLevelActionPointCost();
            settings.FatigueCostPerLevel = _actor.getLevelFatigueCost();
            settings.ZoneOfControlCost = 4;
            settings.AlliedFactions = _actor.getAlliedFactions();
            settings.Faction = _actor.getFaction();
            settings.AllowZoneOfControlPassing = true;
            settings.IsPlayer = true;
            if (!nav.findPath(from, tile, settings, 0)) continue;
            settings.ZoneOfControlCost = 0;
            local cost = nav.getCostForPath(_actor, settings,
                _actor.getActionPoints(), _actor.getFatigueMax() - _actor.getFatigue());
            if (cost.Tiles == 1 && !cost.IsMissingActionPoints && !cost.IsMissingFatigue)
                return tile;
        }
        nav.clearPath();
        return null;
    },
    function update( _root, _plan, _actor, _Tactical, _Const, _Time, _confirm, _log, _warn )
    {
        if (!("OpeningOK" in _plan) || !_plan.OpeningOK ||
            "HostStepDone" in _plan || _actor == null || this.m.Failed) return;
        try
        {
            local gate = _root.CoopTacticalOwnership;
            if (gate.ownerOf(_actor.getID()) != "party_A" || gate.m.LastEpoch != "1")
                throw "host-step-active-owner";
            if (this.m.Settlement != null)
            {
                if (_Time.getRealTimeF() - this.m.SettlementAt > 12.0)
                    throw "host-step-receipt-timeout";
                if (_plan.Role == "party_A")
                {
                    local reported = _root.coopNativeTakeGuestTactical();
                    if (reported == "UNAVAILABLE") return;
                    if (reported != this.m.Settlement.receipt)
                        throw "host-step-receipt-mismatch";
                    _log("COOP_QA_CAMPAIGN_STEP_RECEIPT_VERIFIED");
                }
                else
                {
                    if (_root.coopNativePublishGuestTactical(this.m.Settlement.outgoing) != "QUEUED")
                        return;
                    _log("COOP_QA_CAMPAIGN_STEP_RECEIPT_SENT");
                }
                _plan.HostStepDone <- true;
                delete _root.CoopQAMoveIntent;
                return;
            }
            if (this.m.Selected == null)
            {
                this.m.Selected = this.destination(_Tactical, _Const, _actor);
                if (this.m.Selected == null) throw "host-step-no-route";
                local from = _actor.getTile().SquareCoords;
                this.m.From = { X=from.X, Y=from.Y };
                this.m.AP = _actor.getActionPoints();
                this.m.Fatigue = _actor.getFatigue();
                local self = this;
                _root.CoopQAMoveIntent <- function(actor,tile) {
                    if (actor == null || tile == null || tile.ID != self.m.Selected.ID ||
                        self.m.Intent || !gate.canLocalOrder(_actor, actor, "1")) return false;
                    self.m.Intent = true;
                    _log("COOP_QA_CAMPAIGN_STEP_QUEUED role=" + _plan.Role);
                    return true;
                };
            }
            local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
            if (!manual && !this.m.Probe)
            {
                this.m.Probe = true;
                _log("COOP_QA_CAMPAIGN_STEP_PRESSED role=" + _plan.Role);
                _confirm(_actor,this.m.Selected);
                _confirm(_actor,this.m.Selected);
            }
            local target = this.m.Selected.SquareCoords;
            local wire = "NPSB1;rev=0;TACTICAL_CAMPAIGN_HOST_STEP1;seed=" + _root.coopNativeSessionSeed() +
                ";battle=" + _plan.Battle + ";owner=party_A:1;epoch=1;from=" + this.m.From.X + "," + this.m.From.Y +
                ";to=" + target.X + "," + target.Y + ";ap=" + this.m.AP + ";fat=" + this.m.Fatigue;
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
                if (doc != wire || !gate.canRemoteOrder(_actor, _actor, "1"))
                    throw "host-step-host-order";
                this.m.Ready = true;
            }
            if (!this.m.Ready) return;
            if (!this.m.Started)
            {
                local rechecked = this.destination(_Tactical, _Const, _actor);
                if (rechecked == null || rechecked.ID != this.m.Selected.ID)
                    throw "host-step-vanilla-revalidation";
                this.m.Started = true;
                this.m.StartedAt = _Time.getRealTimeF();
            }
            if (_Time.getRealTimeF() - this.m.StartedAt > 10.0)
                throw "host-step-timeout";
            _actor.onUpdate();
            local nav = _Tactical.getNavigator();
            if (nav.travel(_actor, _actor.getActionPoints(),
                    _actor.getFatigueMax() - _actor.getFatigue())) return;
            local after = _actor.getTile().SquareCoords;
            local ap = _actor.getActionPoints(), fat = _actor.getFatigue();
            if (after.X != target.X || after.Y != target.Y ||
                ap >= this.m.AP || fat <= this.m.Fatigue)
                throw "host-step-transition";
            _Tactical.TurnSequenceBar.updateEntity(_actor.getID());
            local prefix = "TA1;seed=" + _root.coopNativeSessionSeed() + ";battle=" +
                _plan.Battle + ";epoch=1;company=party_B;slot=1;nonce=1;kind=move-receipt" +
                ";x=" + after.X + ";y=" + after.Y + ";fat=" + fat.tointeger() + ";ap=";
            local receipt = prefix + ap.tointeger();
            local outgoing = receipt;
            if ("CoopQARejectMoveReceipt" in _root && _root.CoopQARejectMoveReceipt)
                outgoing = prefix + (ap.tointeger() - 1);
            this.m.Settlement = { receipt=receipt, outgoing=outgoing };
            this.m.SettlementAt = _Time.getRealTimeF();
            _log("COOP_QA_CAMPAIGN_STEP_APPLIED role=" + _plan.Role +
                " to=" + after.X + "," + after.Y + " ap=" + this.m.AP + ":" + ap +
                " fat=" + this.m.Fatigue + ":" + fat);
        }
        catch(e)
        {
            this.m.Failed = true;
            _warn("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
        }
    }
};
