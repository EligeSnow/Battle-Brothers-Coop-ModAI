// Runs a native AI turn for a registered scoped enemy. The next actor is
// not admitted until both engines agree on the result and the host releases it.
this.coop_scoped_ai_turn <- {
    m={ Ctx=null, Before=null, BeforeAt=null, After=null, CompareRev=null,
        AckSeen=false, ReleaseRev=null, Permit=false, PendingNext=false, Finished=false,
        CycleKey=null, EmptyCycles=0 },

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
        if (_actor == null || !_actor.isAlive() || !_actor.isPlacedOnMap() ||
            _actor.isPlayerControlled() || typeof _enemies != "array" ||
            _enemies.len() < 1 || _enemies.len() > 64) return null;
        local result=null, ids={}, slots={};
        foreach (row in _enemies)
        {
            if (typeof row.Slot != "integer" || row.Slot < 1 || row.Slot > 64 || row.Slot in slots) return null;
            slots[row.Slot] <- true;
            // A corpse can lose its old native handle when its final
            // engine references are collected. Its roster slot stays
            // reserved, but it no longer participates in live ID matching.
            if (row.Actor == null || !row.Actor.isAlive() || !row.Actor.isPlacedOnMap()) continue;
            local id=row.Actor.getID();
            if (id < 1 || id in ids) return null;
            ids[id] <- true;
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

    // Count completed native evaluations, not rendered frames or elapsed
    // wall time. A changed action/position/health always resets the count.
    function evaluationCycle(_wasEvaluating,_previousStep,_evaluating,_nextStep)
    {
        // Stock evaluate() may run the complete behavior list from its
        // heat-preparation step (-1) and execute before think() returns.
        return _evaluating && (!_wasEvaluating ||
            (_previousStep >= -1 && _nextStep == -3));
    }

    function recordCycle(_key)
    {
        if (_key == null || typeof _key != "string" || _key.len() == 0) return false;
        if (this.m.CycleKey != _key)
        {
            this.m.CycleKey=_key;
            this.m.EmptyCycles=0;
            return false;
        }
        ++this.m.EmptyCycles;
        return this.m.EmptyCycles >= 4;
    },

    function cycleKey(_snap,_ctx,_const)
    {
        if (_snap == null) return null;
        local key=""+_snap.x+","+_snap.y+","+_snap.ap+","+_snap.fatigue+_snap.body;
        local step=this.new("scripts/coop_scoped_native_step");
        foreach(rows in [_ctx.Rows,_ctx.EnemyList])
        {
            foreach (row in rows)
            {
                local a=row.Actor;
                if (a == null || !a.isAlive()) {key+=";dead";continue;}
                local t=a.getTile();
                if (t == null) return null;
                key+=";"+t.SquareCoords.X+","+t.SquareCoords.Y+","+a.getActionPoints()+","+
                    a.getFatigue()+","+step.condition(a,_const);
            }
        }
        return key;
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
            local agent=actor.getAIAgent();
            if (agent == null) throw "scoped-ai-no-agent";
            local wasEvaluating=agent.isEvaluating(), previousStep=agent.m.NextBehaviorToEvaluate;
            _runAI();
            // The stock think() can finish evaluation and execute it in
            // the same frame; both sampled ends may still report "evaluating".
            local cycle=this.evaluationCycle(wasEvaluating,previousStep,agent.isEvaluating(),agent.m.NextBehaviorToEvaluate);
            if (!agent.isFinished() && "RecoverRaidAI" in c && c.RecoverRaidAI &&
                cycle && agent.isEvaluating() && actor.isAlive() && actor.isPlacedOnMap() &&
                !_tactical.getNavigator().IsTravelling &&
                !_tactical.Entities.isCombatFinished() && bar.getActiveEntity() != null && bar.getActiveEntity().getID() == actor.getID())
            {
                local now=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body);
                local empty=this.recordCycle(this.cycleKey(now,c,_const));
                if (this.m.EmptyCycles == 1 || this.m.EmptyCycles == 3)
                    this.logInfo("COOP_LOCATION_AI_EMPTY_CYCLE role="+c.Role+" epoch="+c.Epoch+" count="+this.m.EmptyCycles);
                if (empty && !actor.isPlayingRenderAnimation())
                {
                    // A repeating native decision changed none of the units.
                    // End only this exhausted decision, still requiring the
                    // same result receipt on both clients before advancing.
                    agent.setFinished(true);
                    this.logInfo("COOP_LOCATION_AI_EMPTY_CYCLE_ENDED role="+c.Role+
                        " epoch="+c.Epoch+" slot="+c.EnemySlot);
                }
            }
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
                    if (remote != doc)
                    {
                        if ("RecoverRaidAI" in c && c.RecoverRaidAI)
                        {
                            local tag="NPSB1;rev=0;SCOPED_AI_RESULT1;";
                            local peer=remote.len() <= 1660 && remote.find(tag) == 0 ? remote.slice(tag.len()) : "unexpected-message";
                            this.logWarning("COOP_LOCATION_AI_RESULT_MISMATCH epoch="+c.Epoch+" slot="+
                                c.EnemySlot+" local="+body+" peer="+peer);
                        }
                        throw "scoped-ai-native-result-differs";
                    }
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
