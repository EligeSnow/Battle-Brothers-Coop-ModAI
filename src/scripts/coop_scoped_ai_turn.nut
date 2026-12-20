// Runs a native AI turn for a registered scoped enemy. The next actor is
// not admitted until both engines agree on the result and the host releases it.
this.coop_scoped_ai_turn <- {
    m={ Ctx=null, Before=null, BeforeAt=null, After=null, CompareRev=null,
        AckSeen=false, ReleaseRev=null, Permit=false, PendingNext=false, PendingNativeWait=false, Finished=false,
        CycleKey=null, EmptyCycles=0, BeforeRound=null, NetWindow=null, StockSkillRhythm=null, DaggerPilot=null },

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

    // Pilot: witness surviving NPC health/armor after a stock reaction.
    // A dead active NPC is never converted into an empty success receipt.
    function reactionVitals(enemy,head,body)
    {
        if(enemy==null || !enemy.isAlive() || !enemy.isPlacedOnMap()) return null;
        local hp=enemy.getHitpoints().tointeger(), h=enemy.getArmor(head).tointeger(),
              b=enemy.getArmor(body).tointeger();
        if(hp<1 || hp>10000 || h<0 || h>10000 || b<0 || b>10000) return null;
        return {HP=hp,Head=h,Body=b};
    },

    function sample( _rows, _enemy, _head, _body, _compareReaction=false )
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
        if(_compareReaction)
        {
            local v=this.reactionVitals(_enemy,_head,_body);
            if(v==null) return null;
            local key=v.HP+","+v.Head+","+v.Body;
            result.ReactionVitals<-v;
            result.body+=";enemyVitals="+key;
            foreach(c in key) result.sum=(result.sum*31+c)%65521;
        }
        return result;
    },

    function captureFallen(c,_tactical,k)
    {
        if(this.m.Before==null || c.Enemy.isAlive()) return null;
        local eliminated=true;
        foreach(e in c.EnemyList)
            if(e.Actor==null || e.Actor.isAlive()){eliminated=false;break;}
        if(eliminated && !_tactical.Entities.isCombatFinished())
            _tactical.Entities.checkCombatFinished(true);
        local model=this.new("scripts/coop_scoped_enemy_fall_evidence");
        local v=model.capture({Before=this.m.Before,Enemy=c.Enemy,Slot=c.EnemySlot,
            Enemies=c.EnemyList,Parties=c.Rows,Epoch=c.Epoch.tointeger()},_tactical.Entities,
            {Head=k.BodyPart.Head,Body=k.BodyPart.Body,EnemyDestroyed=k.Tactical.CombatResult.EnemyDestroyed});
        if(v==null) return null;
        local body=";fall="+v.Kind+";"+v.Body, sum=0;
        foreach(ch in body) sum=(sum*31+ch)%65521;
        if(this.m.StockSkillRhythm!=null)
        {
            local actions=this.m.StockSkillRhythm.receipt();
            if(actions!=null)
            {
                body+=";aiSkills="+actions;
                foreach(ch in actions) sum=(sum*31+ch)%65521;
            }
        }
        return {FallenMode=v.Kind,body=body,sum=sum,x=this.m.Before.x,y=this.m.Before.y,
            ap=0,fatigue=0};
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

    function nativeNext(previous,active,beforeRound,round)
    {
        if(typeof beforeRound!="integer" || typeof round!="integer" ||
            round<beforeRound || round>beforeRound+1) return false;
        return previous!=active || round==beforeRound+1;
    },

    function update( _root, _tactical, _time, _const, _runAI, _seed )
    {
        local c=this.m.Ctx, bar=_tactical.TurnSequenceBar, actor=bar.getActiveEntity();
        if (c == null || this.m.Finished || actor == null) return null;
        if (this.m.PendingNext)
        {
            if (c.Gate.m.AdvancePermitEpoch != null)
            {
                if(this.m.PendingNativeWait&&_time.getRealTimeF()-this.m.BeforeAt>24.0)throw "scoped-ai-wait-no-native-release";
                if (actor.getID() == c.Enemy.getID() && _time.getRound()==this.m.BeforeRound)
                {
                    if(this.m.PendingNativeWait)
                    {
                        if(this.m.DaggerPilot.nativeWaitReady(bar,actor))bar.initNextTurnBecauseOfWait();
                    }
                    else bar.initNextTurn(true);
                }
                return null;
            }
            if (!this.nativeNext(c.Enemy.getID(),actor.getID(),this.m.BeforeRound,_time.getRound())) return null;
            if(this.m.PendingNativeWait&&!c.Enemy.isWaitActionSpent())throw "scoped-ai-wait-not-recorded";
            local owner=c.Gate.ownerOf(actor.getID()), next=(c.Epoch.tointeger()+1).tostring();
            local slot=null;
            if (owner == null)
            {
                local candidates=c.EnemyList;
                if(_time.getRound()==this.m.BeforeRound+1&&"NextEnemyRosterQA" in c&&typeof c.NextEnemyRosterQA=="function")
                {
                    local opened=c.NextEnemyRosterQA(actor);
                    if(opened!=null)candidates=opened;
                }
                slot=this.findEnemy(actor,candidates);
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
            if(this.m.DaggerPilot!=null)
                this.logInfo("BB_COOP_HOST_AI_DAGGER_HANDOFF role="+c.Role+" from="+c.Epoch+
                    " epoch="+next+" owner="+owner+" slot="+slot);
            this.m.Finished=true;
            return { Owner=owner, Slot=slot, Epoch=next, Before=this.m.Before, After=this.m.After };
        }
        if (actor.getID() != c.Enemy.getID() || c.Gate.m.LastEpoch != c.Epoch || actor.isPlayerControlled())
            throw "scoped-ai-wrong-turn";
        local seed=_root.coopNativeSessionSeed(), witness="CompareEnemyReactions" in c && c.CompareEnemyReactions;
        if (this.m.Before == null)
        {
            this.m.Before=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body,witness);
            if (this.m.Before == null) throw "scoped-ai-no-baseline";
            this.m.BeforeAt=_time.getRealTimeF();
            this.m.BeforeRound=_time.getRound();
            local journal="HostActionJournalV1" in c&&c.HostActionJournalV1==true;
            if(journal||("CoopHostDaggerAuthorityPilot" in _root && _root.CoopHostDaggerAuthorityPilot))
            {
                local pilot=this.new("scripts/coop_scoped_ai_dagger_pilot");
                local hammer=journal||("CoopHostHammerAuthorityPilot" in _root && _root.CoopHostHammerAuthorityPilot);
                if(pilot.setup(c,seed,_const,hammer))this.m.DaggerPilot=pilot;
                else if(journal)throw "scoped-ai-authority-unmapped-stock-actor";
            }
            local key="BB-COOP-AI:"+seed+":"+c.Battle+":"+c.Epoch+":"+c.EnemySlot;
            _seed(key);
            if(!journal&&"CoopStableStockAiEnabled" in _root && _root.CoopStableStockAiEnabled)
            {
                local rhythm=this.new("scripts/coop_scoped_ai_rhythm");
                if(!rhythm.setup(actor,c.Epoch,c.Role,key,_seed,function(msg){this.logInfo(msg);}.bindenv(this)))
                    throw "scoped-ai-rhythm-init";
                this.m.StockSkillRhythm=rhythm;
            }
            if("CoopStockNetRngEnabled" in _root && _root.CoopStockNetRngEnabled &&
                actor.getSkills().hasSkill("effects.net") && actor.getCurrentProperties().IsRooted)
            {
                local sk=actor.getSkills().getSkillByID("actives.break_free");
                if(sk==null) throw "scoped-ai-net-missing-native-skill";
                this.m.NetWindow={Actor=actor.getID(),Key=key,Epoch=c.Epoch,Role=c.Role,Seed=_seed,
                    Choice=0,Attempt=0,Fix=true};
                this.logInfo("BB_COOP_NET_AI_BASELINE role="+c.Role+" epoch="+c.Epoch+
                    " chance="+sk.getChance()+" ap="+this.m.Before.ap+
                    " zoc="+actor.getTile().getZoneOfControlCountOtherThan(actor.getAlliedFactions()));
            }
        }
        if(this.m.DaggerPilot!=null)
        {
            if(_time.getRealTimeF()-this.m.BeforeAt>24.0)throw "dagger-pilot-turn-timeout";
            if(!this.m.DaggerPilot.tick(_root,_runAI,_tactical,_time))return null;
            this.m.After=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body,witness);
            if(this.m.After==null || !c.Gate.permitAdvance(actor,c.Epoch))throw "dagger-pilot-cannot-advance";
            this.logInfo("BB_COOP_HOST_AI_DAGGER_TURN_CONFIRMED role="+c.Role+" epoch="+c.Epoch+
                " steps="+this.m.DaggerPilot.m.Count);
            if("BeforeEnemyRelease" in c && c.BeforeEnemyRelease!=null)
                c.BeforeEnemyRelease(actor,c.EnemySlot,this.m.DaggerPilot);
            this.m.PendingNext=true;
            this.m.PendingNativeWait=this.m.DaggerPilot.m.WaitRequested;
            if(this.m.PendingNativeWait)
            {
                if(this.m.DaggerPilot.nativeWaitReady(bar,actor))bar.initNextTurnBecauseOfWait();
                this.logInfo("BB_COOP_HOST_AI_NATIVE_WAIT_RELEASE role="+c.Role+" epoch="+c.Epoch+" slot="+c.EnemySlot);
            }
            else bar.initNextTurn(true);
            return null;
        }
        local recoverFall=("EnemyFallRecovery" in c && c.EnemyFallRecovery==true) ||
            ("CoopEnemyFallRecoveryPilot" in _root && _root.CoopEnemyFallRecoveryPilot==true);
        if(this.m.After==null && recoverFall)
            this.m.After=this.captureFallen(c,_tactical,_const);
        if (_time.getRealTimeF()-this.m.BeforeAt > 24.0) throw "scoped-ai-timeout stage="+(this.m.After == null ? "native" : "compare")+
            " decoded="+(this.m.CompareRev == null ? 0 : 1)+" ready="+this.m.AckSeen+" release="+(this.m.ReleaseRev == null ? 0 : 1);
        if (this.m.After == null)
        {
            local agent=actor.getAIAgent();
            if (agent == null) throw "scoped-ai-no-agent";
            local wasEvaluating=agent.isEvaluating(), previousStep=agent.m.NextBehaviorToEvaluate;
            local net=this.m.NetWindow, rhythm=this.m.StockSkillRhythm;
            if("CoopNetAiWindow" in _root || "CoopStableStockAiWindow" in _root) throw "scoped-ai-native-reentry";
            if(net!=null) _root.CoopNetAiWindow <- net;
            if(rhythm!=null) _root.CoopStableStockAiWindow <- rhythm;
            try { _runAI(); }
            catch(e)
            {
                if(net!=null) delete _root.CoopNetAiWindow;
                if(rhythm!=null) delete _root.CoopStableStockAiWindow;
                throw e;
            }
            if(net!=null) delete _root.CoopNetAiWindow;
            if(rhythm!=null) delete _root.CoopStableStockAiWindow;
            // The stock think() can finish evaluation and execute it in
            // the same frame; both sampled ends may still report "evaluating".
            local cycle=this.evaluationCycle(wasEvaluating,previousStep,agent.isEvaluating(),agent.m.NextBehaviorToEvaluate);
            if (!agent.isFinished() && "RecoverRaidAI" in c && c.RecoverRaidAI &&
                cycle && agent.isEvaluating() && actor.isAlive() && actor.isPlacedOnMap() &&
                !_tactical.getNavigator().IsTravelling &&
                !_tactical.Entities.isCombatFinished() && bar.getActiveEntity() != null && bar.getActiveEntity().getID() == actor.getID())
            {
                local now=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body,witness);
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
            local a=null;
            if(recoverFall) a=this.captureFallen(c,_tactical,_const);
            if(a==null && !agent.isFinished()) return null;
            if(a==null) a=this.sample(c.Rows,actor,_const.BodyPart.Head,_const.BodyPart.Body,witness);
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
            if(this.m.NetWindow!=null)
            {
                local sk=actor.getSkills().getSkillByID("actives.break_free");
                local v=this.m.NetWindow, rooted=actor.getCurrentProperties().IsRooted;
                local witness=""+(rooted?1:0)+","+(sk==null?0:sk.getChance())+","+v.Attempt+","+v.Choice;
                a.body+=";net="+witness;
                foreach(ch in witness) a.sum=(a.sum*31+ch)%65521;
                this.logInfo("BB_COOP_NET_AI_TERMINAL role="+c.Role+" epoch="+c.Epoch+" net="+witness);
            }
            if(this.m.StockSkillRhythm!=null)
            {
                local actions=this.m.StockSkillRhythm.receipt();
                if(actions!=null)
                {
                    a.body+=";aiSkills="+actions;
                    foreach(ch in actions)a.sum=(a.sum*31+ch)%65521;
                }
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
                        if(this.m.StockSkillRhythm!=null)
                        {
                            local prefix="NPSB1;rev=0;SCOPED_AI_RESULT1;";
                            local confirmed=remote.len()<=1660 && remote.find(prefix)==0 ?
                                remote.slice(prefix.len()):"unexpected-message";
                            this.logWarning("BB_COOP_STOCK_AI_RHYTHM_MISMATCH epoch="+c.Epoch+" enemy="+
                                c.EnemySlot+" local="+body+" peer="+confirmed);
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
        if("FallenMode" in a)
        {
            this.logInfo("BB_COOP_SCOPED_ENEMY_FALL_COMMITTED role="+c.Role+" epoch="+c.Epoch+
                " slot="+c.EnemySlot+" outcome="+a.FallenMode);
            if(a.FallenMode=="victory")
            {
                this.m.Finished=true;
                return {Terminal=true};
            }
        }
        if (!c.Gate.permitAdvance(actor,c.Epoch)) throw "scoped-ai-cannot-advance";
        this.m.PendingNext=true;
        bar.initNextTurn(true);
        return null;
    }
};
