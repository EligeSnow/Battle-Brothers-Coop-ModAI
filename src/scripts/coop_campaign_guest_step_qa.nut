// Guest-owned navigation within the same campaign fight. The host checks a
// normal movement request against its own active fighter and navigator.
this.coop_campaign_guest_step_qa <- {
    m = { Selected=null, From=null, AP=null, Fatigue=null, Pressed=false, Sent=false,
        Intent=false, Request=null, Commit=null, Revision=null, Ready=false,
        StartedAt=null, ResultReceipt=null, PeerApplied=false, Done=false, Failed=false },
    function destination( _Tactical, _Const, _actor, _wanted )
    {
        if (_wanted == null || _actor.getCurrentProperties().IsRooted) return null;
        local from = _actor.getTile(), nav = _Tactical.getNavigator();
        if (from == null) return null;
        for (local i = 0; i < 6; i = ++i)
        {
            if (!from.hasNextTile(i)) continue;
            local tile = from.getNextTile(i);
            if (tile == null || tile.ID != _wanted.ID || !tile.IsEmpty || !tile.IsDiscovered ||
                tile.Type == _Const.Tactical.TerrainType.Impassable) continue;
            local cfg = nav.createSettings();
            cfg.ActionPointCosts = _actor.getActionPointCosts();
            cfg.FatigueCosts = _actor.getFatigueCosts();
            cfg.FatigueCostFactor = _Const.Movement.FatigueCostFactor;
            cfg.ActionPointCostPerLevel = _actor.getLevelActionPointCost();
            cfg.FatigueCostPerLevel = _actor.getLevelFatigueCost();
            cfg.ZoneOfControlCost = 4;
            cfg.AlliedFactions = _actor.getAlliedFactions();
            cfg.Faction = _actor.getFaction();
            cfg.AllowZoneOfControlPassing = true;
            cfg.IsPlayer = true;
            if (!nav.findPath(from,tile,cfg,0)) continue;
            cfg.ZoneOfControlCost = 0;
            local cost = nav.getCostForPath(_actor,cfg,_actor.getActionPoints(),
                _actor.getFatigueMax() - _actor.getFatigue());
            if (cost.Tiles == 1 && !cost.IsMissingActionPoints && !cost.IsMissingFatigue)
                return tile;
        }
        nav.clearPath();
        return null;
    },
    function request( _root, _plan )
    {
        local target=this.m.Selected.SquareCoords;
        return "TA1;seed=" + _root.coopNativeSessionSeed() + ";battle=" + _plan.Battle +
            ";epoch=4;company=party_B;slot=3;nonce=7;kind=move;fromX=" + this.m.From.X + ";fromY=" +
            this.m.From.Y + ";x=" + target.X + ";y=" + target.Y + ";ap=" + this.m.AP + ";fat=" + this.m.Fatigue;
    },
    function update( _root, _plan, _actor, _Tactical, _Const, _Time, _confirm, _log, _warn )
    {
        if (!("RangedHandoffDone" in _plan) || "GuestStepDone" in _plan ||
            _actor == null || this.m.Failed) return;
        try
        {
            local gate = _root.CoopTacticalOwnership;
            if (gate.ownerOf(_actor.getID()) != "party_B" || gate.m.LastEpoch != "4")
                throw "guest-step-active-owner";
            if (this.m.From == null)
            {
                local start=_actor.getTile().SquareCoords;
                this.m.From = { X=start.X, Y=start.Y };
                this.m.AP = _actor.getActionPoints();
                this.m.Fatigue = _actor.getFatigue();
                local self = this;
                _root.CoopQAMoveIntent <- function(actor,tile) {
                    if (actor == null || tile == null || self.m.Intent ||
                        !gate.canLocalOrder(_actor,actor,"4")) return false;
                    local target = self.destination(_Tactical,_Const,_actor,tile);
                    if (target == null) return false;
                    self.m.Selected = target;
                    self.m.Intent = true;
                    _log("COOP_QA_CAMPAIGN_GUEST_STEP_QUEUED role=" + _plan.Role);
                    return true;
                };
            }
            if (this.m.ResultReceipt != null)
            {
                local final = "NPSB1;rev=0;TACTICAL_GUEST_STEP_ACCEPT1;seed=" + _root.coopNativeSessionSeed() +
                    ";battle=" + _plan.Battle + ";slot=3;epoch=4";
                if (_plan.Role == "party_A")
                {
                    if (!this.m.PeerApplied)
                    {
                        local report = _root.coopNativeTakeGuestTactical();
                        if (report == "UNAVAILABLE") return;
                        if (report != this.m.ResultReceipt) throw "guest-step-receipt-mismatch";
                        this.m.PeerApplied = true;
                        _log("COOP_QA_CAMPAIGN_GUEST_STEP_RECEIPT_VERIFIED");
                    }
                    if (this.m.Commit == null)
                    {
                        local response = _root.coopNativePublishNpcEntityStream(final);
                        if (response.slice(0,7) == "QUEUED:") this.m.Commit = response.slice(7);
                        return;
                    }
                    if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.Commit) return;
                }
                else
                {
                    if (!this.m.PeerApplied)
                    {
                        if (_root.coopNativePublishGuestTactical(this.m.ResultReceipt) != "QUEUED")
                            return;
                        this.m.PeerApplied = true;
                        _log("COOP_QA_CAMPAIGN_GUEST_STEP_RECEIPT_SENT");
                        return;
                    }
                    local commit = _root.coopNativeNextNpcEntityStream();
                    if (commit == "UNAVAILABLE") return;
                    if (commit != final) throw "guest-step-final-commit";
                }
                _plan.GuestStepDone <- true;
                delete _root.CoopQAMoveIntent;
                return;
            }

            local manual = "CoopQACampaignManualAttack" in _root && _root.CoopQACampaignManualAttack;
            if (!manual && !this.m.Pressed)
            {
                this.m.Pressed = true;
                local target = _Tactical.getTileSquare(12,17);
                _log("COOP_QA_CAMPAIGN_GUEST_STEP_PRESSED role=" + _plan.Role);
                _confirm(_actor,target);
                _confirm(_actor,target);
            }
            local envelope = "NPSB1;rev=0;TACTICAL_GUEST_STEP1;";
            if (_plan.Role == "party_A")
            {
                if (this.m.Request == null)
                {
                    local arrived = _root.coopNativeTakeGuestTactical();
                    if (arrived == "UNAVAILABLE") return;
                    if (!gate.canRemoteOrder(_actor,_actor,"4"))
                        throw "guest-step-nonowner";
                    local codec=this.new("scripts/coop_tactical_roster_manifest");
                    local cells=codec.splitChar(arrived,59);
                    if (cells.len() != 14 || cells[10].slice(0,2) != "x=" || cells[11].slice(0,2) != "y=")
                        throw "guest-step-target-format";
                    local x=codec.parseNumber(cells[10].slice(2),31), y=codec.parseNumber(cells[11].slice(2),31);
                    if (x==null || y==null) throw "guest-step-target-limits";
                    this.m.Selected=this.destination(_Tactical,_Const,_actor,_Tactical.getTileSquare(x,y));
                    if (this.m.Selected==null || arrived != this.request(_root,_plan))
                        throw "guest-step-replay-route-denied";
                    this.m.Request=arrived;
                    _log("COOP_QA_CAMPAIGN_GUEST_STEP_ADMITTED");
                }
                if (this.m.Revision == null)
                {
                    local res=_root.coopNativePublishNpcEntityStream(envelope + this.m.Request);
                    if (res.slice(0,7) == "QUEUED:") this.m.Revision=res.slice(7);
                    return;
                }
                this.m.Ready=_root.coopNativeNpcEntityStreamAckedRevision()==this.m.Revision;
            }
            else if (!this.m.Ready)
            {
                if (!this.m.Sent)
                {
                    if (!this.m.Intent || this.m.Selected == null) return;
                    this.m.Request=this.request(_root,_plan);
                    if (_root.coopNativePublishGuestTactical(this.m.Request) == "QUEUED")
                        this.m.Sent=true;
                    return;
                }
                local doc=_root.coopNativeNextNpcEntityStream();
                if (doc=="UNAVAILABLE") return;
                if (doc!=envelope + this.m.Request || !gate.canLocalOrder(_actor,_actor,"4"))
                    throw "guest-step-host-document";
                this.m.Ready=true;
            }
            if (!this.m.Ready) return;
            if (this.m.StartedAt == null)
            {
                local replanned=this.destination(_Tactical,_Const,_actor,this.m.Selected);
                if (replanned==null || replanned.ID != this.m.Selected.ID) throw "guest-step-route-changed";
                this.m.StartedAt=_Time.getRealTimeF();
            }
            if (_Time.getRealTimeF()-this.m.StartedAt > 10.0) throw "guest-step-timeout";
            _actor.onUpdate();
            if (_Tactical.getNavigator().travel(_actor,_actor.getActionPoints(),
                    _actor.getFatigueMax()-_actor.getFatigue())) return;
            local after=_actor.getTile().SquareCoords, target=this.m.Selected.SquareCoords;
            local ap=_actor.getActionPoints(), fat=_actor.getFatigue();
            if (after.X!=target.X || after.Y!=target.Y || ap>=this.m.AP || fat<=this.m.Fatigue)
                throw "guest-step-result";
            _Tactical.TurnSequenceBar.updateEntity(_actor.getID());
            this.m.ResultReceipt="TA1;seed=" + _root.coopNativeSessionSeed() + ";battle=" + _plan.Battle +
                ";epoch=4;company=party_B;slot=3;nonce=8;kind=move-receipt;x=" + after.X + ";y=" + after.Y +
                ";fat=" + fat.tointeger() + ";ap=" + ap.tointeger();
            _log("COOP_QA_CAMPAIGN_GUEST_STEP_APPLIED role=" + _plan.Role +
                " to=" + after.X + "," + after.Y + " ap=" + this.m.AP + ":" + ap +
                " fat=" + this.m.Fatigue + ":" + fat);
        }
        catch(e)
        {
            this.m.Failed=true;
            _warn("COOP_QA_CAMPAIGN_TACTICAL_FAILED " + e);
        }
    }
};
