// Two native clients agree that every fighter of B withdrew alive before
// the host removes B's assignment. A's battle and loot remain untouched.
this.coop_scoped_company_withdrawal <- {
    m={Ctx=null, Snapshot=null, Offset=null, Sent=false, Confirmed=false, Closed=false, Applied=false},

    function prepare( _root, _q )
    {
        if (this.m.Ctx != null || _q == null || _q.Gate == null ||
            _q.Gate.m.BattleId != _q.Battle || _q.Gate.m.LocalCompany != _q.Role ||
            _q.Gate.m.LastEpoch == "0" || _q.Gate.m.LastEpoch.len() > 6 ||
            (_q.Role != "party_A" && _q.Role != "party_B")) return false;
        local codec=this.new("scripts/coop_encounter_snapshot"), view=codec.decode(_root.coopNativeEncounterSnapshot());
        if (view == null || view.A.Id != _q.Battle || view.B.Id != _q.Battle ||
            view.A.Opponent != _q.Opponent || view.B.Opponent != _q.Opponent) return false;
        local report=this.new("scripts/coop_retreat_world_settlement").capture(_q.Rows,_q.Retreated,"party_B",_q.Battle);
        if (report == null) return false;
        local stay=0;
        foreach (r in _q.Rows)
            if (r.Company == "party_A" && r.Actor != null && r.Actor.isAlive() && r.Actor.isPlacedOnMap()) ++stay;
        if (stay == 0) return false;
        this.m.Ctx=_q;
        this.m.Snapshot=report;
        this.m.Offset=_q.Time.getRealTimeF();
        return true;
    },

    function tick( _root )
    {
        local q=this.m.Ctx;
        if (q == null || this.m.Closed) return false;
        if (q.Time.getRealTimeF()-this.m.Offset > 15.0) throw "scoped-withdrawal-timeout";
        local seed=_root.coopNativeSessionSeed(), epoch=q.Gate.m.LastEpoch;
        local proof=this.m.Snapshot.Proof, stamp=0;
        for (local i=0;i<proof.len();++i) stamp=(stamp*41+proof[i])%65521;
        local doc="NPSB1;rev=0;SCOPED_WITHDRAW_READY1;seed="+seed+";epoch="+epoch+";"+proof;
        local ack="TA1;seed="+seed+";battle="+q.Battle+";epoch="+epoch+
            ";company=party_B;slot=1;nonce=501;kind=ai-receipt;ap=0;fat=0;stamp="+stamp;
        if (q.Role == "party_A" && !this.m.Confirmed)
        {
            if (!("Revision" in this.m))
            {
                local next=_root.coopNativePublishNpcEntityStream(doc);
                if (next.slice(0,7) == "QUEUED:") this.m.Revision <- next.slice(7);
                return false;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.Revision) return false;
            local got=_root.coopNativeTakeGuestTactical();
            if (got == "UNAVAILABLE") return false;
            if (got != ack || _root.coopNativeWithdrawVerifiedGuestCompany(q.Battle) != "ACK" ||
                _root.coopNativeWithdrawVerifiedGuestCompany(q.Battle) != "REJECT")
                throw "scoped-withdrawal-confirmation-failed";
            this.m.Confirmed=true;
        }
        if (q.Role == "party_B")
        {
            if (!this.m.Confirmed)
            {
                local proofFromHost=_root.coopNativeNextNpcEntityStream();
                if (proofFromHost == "UNAVAILABLE") return false;
                if (proofFromHost != doc) throw "scoped-withdrawal-roster-differs";
                this.m.Confirmed=true;
            }
            if (!this.m.Sent)
            {
                if (_root.coopNativePublishGuestTactical(ack) != "QUEUED") return false;
                this.m.Sent=true;
            }
        }
        local live=this.new("scripts/coop_encounter_snapshot").decode(_root.coopNativeEncounterSnapshot());
        if (live == null || live.B.Id != "0" || live.A.Id != q.Battle ||
            live.A.Opponent != q.Opponent || live.A.Authority != "party_A") return false;
        this.m.Closed=true;
        return true;
    },

    function restoreGuest( _roster )
    {
        if (!this.m.Closed || this.m.Applied || this.m.Ctx.Role != "party_B") return null;
        local holder=this.new("scripts/coop_retreat_world_settlement");
        local result=holder.applyOwn(this.m.Snapshot,this.m.Snapshot.Proof,"party_B",this.m.Ctx.Battle,_roster);
        if (result != null) this.m.Applied=true;
        return result;
    }
};
