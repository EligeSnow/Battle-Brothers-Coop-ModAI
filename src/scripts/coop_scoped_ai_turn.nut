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
        local list="Enemies" in _ctx ? _ctx.Enemies : [{Actor=_ctx.Enemy,Slot=1}];
        local slot=this.findEnemy(_ctx.Enemy,list);
        if (slot == null) return false;
        this.m.Ctx=clone _ctx;
        this.m.Ctx.EnemyList <- list;
        this.m.Ctx.EnemySlot <- slot;
        return true;
    },

    // Resolve by stable roster slot, not by process-local actor ID on the wire.
    function findEnemy( _actor, _enemies )
    {
        if (_actor == null || _actor.isPlayerControlled() || typeof _enemies != "array" ||
            _enemies.len() < 1 || _enemies.len() > 64) return null;
        local result=null, ids={}, slots={};
        foreach (row in _enemies)
        {
            if (row.Actor == null || typeof row.Slot != "integer" || row.Slot < 1 || row.Slot > 64) return null;
            local id=row.Actor.getID();
            if (id in ids || row.Slot in slots) return null;
            ids[id] <- true;
            slots[row.Slot] <- true;
            if (id == _actor.getID()) result=row.Slot;
        }
        return result;
    },

    function sample( _rows, _enemy, _head, _body )
    {
        local alive=[], fallen=[];
        foreach (row in _rows)
        {
            if (row.Actor == null) return null;
            if (row.Actor.isAlive()) alive.push(row);
            else fallen.push(row);
        }
        local result=this.new("scripts/coop_campaign_enemy_turn_qa").sample(alive,_enemy,_head,_body);
        if (result == null) return null;
        foreach (row in fallen)
        {
            result.body+=";"+row.Company+":"+row.Slot+",fallen";
            result.sum=(result.sum*31+row.Slot*23+(row.Company == "party_A" ? 5 : 11))%65521;
        }
        return result;
    },

    function update( _root, _tactical, _time, _const, _runAI, _seed )
    {
        local c=this.m.Ctx, bar=_tactical.TurnSequenceBar, actor=bar.getActiveEntity();
        if (c == null || this.m.Finished || actor == null) return null;
        if (this.m.PendingNext)
        {
            if (c.Gate.m.AdvancePermitEpoch != null)
            {
                if (actor.getID() == c.Enemy.getID()) bar.initNextTurn(true);
                return null;
            }
            if (actor.getID() == c.Enemy.getID()) return null;
            local owner=c.Gate.ownerOf(actor.getID()), next=(c.Epoch.tointeger()+1).tostring();
            local slot=null;
            if (owner == null)
            {
                slot=this.findEnemy(actor,c.EnemyList);
                owner="enemy";
            }
            else
            {
                foreach (row in c.Rows)
                    if (row.Actor != null && row.Actor.getID() == actor.getID() && row.Company == owner)
                    {
                        if (slot != null) throw "scoped-ai-duplicate-next-actor";
                        slot=row.Slot;
                    }
            }
            if (slot == null || !c.Gate.recordHostTurn(actor,next)) throw "scoped-ai-next-slot";
            this.m.Finished=true;
            return { Owner=owner, Slot=slot, Epoch=next, Before=this.m.Before, After=this.m.After };
        }
        if (actor.getID() != c.Enemy.getID() || c.Gate.m.LastEpoch != c.Epoch || actor.isPlayerControlled())
            throw "scoped-ai-wrong-turn";
        local seed=_root.coopNativeSessionSeed();
        if (this.m.Before == null)
        {
            this.m.Before=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body);
            if (this.m.Before == null) throw "scoped-ai-no-baseline";
            this.m.BeforeAt=_time.getRealTimeF();
            _seed("BB-COOP-AI:"+seed+":"+c.Battle+":"+c.Epoch+":"+c.EnemySlot);
        }
        if (_time.getRealTimeF()-this.m.BeforeAt > 24.0) throw "scoped-ai-timeout stage="+(this.m.After == null ? "native" : "compare")+
            " decoded="+(this.m.CompareRev == null ? 0 : 1)+" ready="+this.m.AckSeen+" release="+(this.m.ReleaseRev == null ? 0 : 1);
        if (this.m.After == null)
        {
            _runAI();
            local agent=actor.getAIAgent();
            if (agent == null) throw "scoped-ai-no-agent";
            if (!agent.isFinished()) return null;
            local a=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body);
            if (a == null)
            {
                if (!_tactical.Entities.isCombatFinished() &&
                    (!actor.isAlive() || !actor.isPlacedOnMap()))
                    _tactical.Entities.checkCombatFinished(true);
                if (_tactical.Entities.isCombatFinished() &&
                    _tactical.Entities.getCombatResult() == _const.Tactical.CombatResult.EnemyRetreated)
                {
                    this.m.Finished=true;
                    return { Terminal=true };
                }
                throw "scoped-ai-no-result";
            }
            this.m.After=a;
        }
        local a=this.m.After;
        local body="seed="+seed+";battle="+c.Battle+";epoch="+c.Epoch+
            ";enemy="+c.EnemySlot+","+a.x+","+a.y+","+a.ap+","+a.fatigue+a.body;
        local doc="NPSB1;rev=0;SCOPED_AI_RESULT1;"+body;
        local release="NPSB1;rev=0;SCOPED_AI_RELEASE1;seed="+seed+";battle="+c.Battle+";epoch="+c.Epoch+";enemy="+c.EnemySlot;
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
