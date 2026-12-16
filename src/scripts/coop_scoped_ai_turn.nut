// Runs a native AI turn for a registered scoped enemy. The next actor is
// not admitted until both engines agree on the result and the host releases it.
this.coop_scoped_ai_turn <- {
    m={ Ctx=null, Before=null, BeforeAt=null, After=null, CompareRev=null,
        AckSeen=false, ReleaseRev=null, Permit=false, PendingNext=false, Finished=false },

    function configure( _ctx )
    {
        if (this.m.Ctx != null || _ctx == null || _ctx.Gate == null || _ctx.Enemy == null ||
            _ctx.Role != _ctx.Gate.m.LocalCompany || _ctx.Battle != _ctx.Gate.m.BattleId ||
            _ctx.Epoch != _ctx.Gate.m.LastEpoch || _ctx.Epoch.len() > 6 ||
            _ctx.Enemy.getID() != _ctx.Gate.m.ActiveActorId ||
            _ctx.Gate.ownerOf(_ctx.Enemy.getID()) != null || _ctx.Enemy.isPlayerControlled()) return false;
        this.m.Ctx=_ctx;
        return true;
    },

    function update( _root, _tactical, _time, _const, _runAI, _seed )
    {
        local c=this.m.Ctx, bar=_tactical.TurnSequenceBar, actor=bar.getActiveEntity();
        if (c == null || this.m.Finished || actor == null) return null;
        if (this.m.PendingNext)
        {
            if (c.Gate.m.AdvancePermitEpoch != null || actor.getID() == c.Enemy.getID()) return null;
            local owner=c.Gate.ownerOf(actor.getID()), next=(c.Epoch.tointeger()+1).tostring();
            if (owner == null || !c.Gate.recordHostTurn(actor,next)) throw "scoped-ai-next-owner";
            foreach (row in c.Rows)
                if (row.Actor != null && row.Actor.getID() == actor.getID() && row.Company == owner)
                {
                    this.m.Finished=true;
                    return { Owner=owner, Slot=row.Slot, Epoch=next, Before=this.m.Before, After=this.m.After };
                }
            throw "scoped-ai-next-slot";
        }
        if (actor.getID() != c.Enemy.getID() || c.Gate.m.LastEpoch != c.Epoch || actor.isPlayerControlled())
            throw "scoped-ai-wrong-turn";
        local seed=_root.coopNativeSessionSeed();
        if (this.m.Before == null)
        {
            this.m.Before=this.new("scripts/coop_campaign_enemy_turn_qa").sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body);
            if (this.m.Before == null) throw "scoped-ai-no-baseline";
            this.m.BeforeAt=_time.getRealTimeF();
            _seed("BB-COOP-AI:"+seed+":"+c.Battle+":"+c.Epoch);
        }
        if (_time.getRealTimeF()-this.m.BeforeAt > 24.0) throw "scoped-ai-timeout stage="+(this.m.After == null ? "native" : "compare")+
            " decoded="+(this.m.CompareRev == null ? 0 : 1)+" ready="+this.m.AckSeen+" release="+(this.m.ReleaseRev == null ? 0 : 1);
        if (this.m.After == null)
        {
            _runAI();
            local agent=actor.getAIAgent();
            if (agent == null) throw "scoped-ai-no-agent";
            if (!agent.isFinished()) return null;
            local a=this.new("scripts/coop_campaign_enemy_turn_qa").sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body);
            if (a == null) throw "scoped-ai-no-result";
            this.m.After=a;
        }
        local a=this.m.After;
        local body="seed="+seed+";battle="+c.Battle+";epoch="+c.Epoch+
            ";enemy="+a.x+","+a.y+","+a.ap+","+a.fatigue+a.body;
        local doc="NPSB1;rev=0;SCOPED_AI_RESULT1;"+body;
        local release="NPSB1;rev=0;SCOPED_AI_RELEASE1;seed="+seed+";battle="+c.Battle+";epoch="+c.Epoch;
        local proof="TA1;seed="+seed+";battle="+c.Battle+";epoch="+c.Epoch+
            ";company=party_B;slot=1;nonce=16384;kind=ai-receipt;ap="+a.ap+";fat="+a.fatigue+";stamp="+a.sum;
        if (c.Role == "party_A")
        {
            if (this.m.CompareRev == null)
            {
                local sent=_root.coopNativePublishNpcEntityStream(doc);
                if (sent.slice(0,7) == "QUEUED:") this.m.CompareRev=sent.slice(7);
                return null;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.CompareRev && this.m.ReleaseRev == null) return null;
            if (!this.m.AckSeen)
            {
                local received=_root.coopNativeTakeGuestTactical();
                if (received == "UNAVAILABLE") return null;
                if (received != proof) throw "scoped-ai-unconfirmed-result";
                this.m.AckSeen=true;
            }
            if (this.m.ReleaseRev == null)
            {
                local sent=_root.coopNativePublishNpcEntityStream(release);
                if (sent.slice(0,7) == "QUEUED:") this.m.ReleaseRev=sent.slice(7);
                return null;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.ReleaseRev) return null;
        }
        else
        {
            if (!this.m.AckSeen)
            {
                if (this.m.CompareRev == null)
                {
                    local remote=_root.coopNativeNextNpcEntityStream();
                    if (remote == "UNAVAILABLE") return null;
                    if (remote != doc) throw "scoped-ai-native-result-differs";
                    this.m.CompareRev=true;
                }
                if (_root.coopNativePublishGuestTactical(proof) != "QUEUED") return null;
                this.m.AckSeen=true;
                return null;
            }
            local remote=_root.coopNativeNextNpcEntityStream();
            if (remote == "UNAVAILABLE") return null;
            if (remote != release) throw "scoped-ai-unconfirmed-release";
        }
        if (!c.Gate.permitAdvance(actor,c.Epoch)) throw "scoped-ai-cannot-advance";
        this.m.PendingNext=true;
        bar.initNextTurn(true);
        return null;
    }
};
