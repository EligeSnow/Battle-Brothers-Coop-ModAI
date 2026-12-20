// Scoped tactical runtime adapter. It installs ordinary game input callbacks
// and waits for them; it never picks a move, a target or an end-turn for either player.
this.coop_scoped_battle_driver <- {
    m={ Ctx=null, Controls=null, Channel=null, AI=null, Input=null, SkipRound=null, Swaps=null, Failed=false, Stopped=false },

    function start( _ctx, _root, _tactical, _const )
    {
        if (this.m.Ctx != null || _ctx == null || _root == null || _ctx.Gate == null ||
            _ctx.Role != _ctx.Gate.m.LocalCompany || _ctx.Battle != _ctx.Gate.m.BattleId ||
            "CoopQAMoveIntent" in _root || "CoopQAEndTurnIntent" in _root ||
            "CoopScopedAttackIntent" in _root || "CoopScopedRetreatIntent" in _root) return false;
        local controls=this.new("scripts/coop_scoped_player_controls");
        local channel=this.new("scripts/coop_scoped_action_channel");
        if (!controls.configure(_ctx) || !channel.configure(_ctx.Role,_ctx.Battle,_root.coopNativeSessionSeed(),controls))
            return false;
        if (controls.m.Retreat != null && _ctx.Role == "party_A" && _root.coopNativeArmRetreatInbox() != "READY")
            return false;
        if (controls.m.Bandage != null && _ctx.Role == "party_A" &&
            (!("coopNativeArmScopedBandage" in _root) || _root.coopNativeArmScopedBandage(_ctx.Battle)!="READY"))
            return false;
        if (_ctx.Role=="party_A" && "AllowGuestExtendedStances" in _ctx && _ctx.AllowGuestExtendedStances &&
            (!("AllowHostExtendedStances" in _ctx) || !_ctx.AllowHostExtendedStances ||
             !("coopNativeArmScopedExtendedStances" in _root) ||
             _root.coopNativeArmScopedExtendedStances(_ctx.Battle)!="READY")) return false;
        if (controls.m.BreakFree!=null && _ctx.Role=="party_A" &&
            (!("coopNativeArmScopedExtendedStances" in _root) ||
             _root.coopNativeArmScopedExtendedStances(_ctx.Battle)!="READY")) return false;
        if (_ctx.Role=="party_A" && "AllowGuestNet" in _ctx && _ctx.AllowGuestNet &&
            (!("coopNativeArmScopedThrowNet" in _root) ||
             _root.coopNativeArmScopedThrowNet(_ctx.Battle)!="READY")) return false;
        this.m.Ctx=_ctx;
        this.m.Controls=controls;
        this.m.Channel=channel;
        this.m.Swaps=[];
        local me=this;
        local move=function(actor,tile){return me.submit("move",actor,tile,null,_tactical,_const);};
        local finish=function(actor){return me.submit("turn",actor,null,null,_tactical,_const);};
        local hit=function(actor,tile,skill,hand=null){
            local kind=skill == "actives.spearwall" || skill == "actives.shieldwall" || skill=="actives.recover" ? "stance" : "melee";
            if (skill=="actives.riposte" || skill=="actives.indomitable" || skill=="actives.break_free" || skill=="actives.drums_of_war") kind="stance";
            if (skill=="actives.bandage_ally") kind="bandage";
            if (skill=="actives.throw_net") kind="net";
            if (skill=="actives.footwork") kind="footwork";
            return me.submit(kind,actor,tile,skill,_tactical,_const,hand);
        };
        local retreat=function(actor){return me.submit("retreat",actor,null,null,_tactical,_const);};
        this.m.Input={ Move=move, Turn=finish, Hit=hit, Retreat=retreat };
        if (controls.m.Retreat != null) _root.CoopScopedRetreatIntent <- retreat;
        _root.CoopQAMoveIntent <- move;
        _root.CoopQAEndTurnIntent <- finish;
        _root.CoopScopedAttackIntent <- hit;
        return true;
    },

    function submit( _kind, _actor, _tile, _skill, _tactical, _const, _hand=null )
    {
        if (!this.localInput(_tactical)) return false;
        return _hand==null ? this.m.Channel.choose(_kind,_actor,_tile,_skill,_tactical,_const) :
            this.m.Channel.choose(_kind,_actor,_tile,_skill,_tactical,_const,_hand);
    },

    // End Round is a local preference. Only this party's eligible turns
    // are submitted, each through the ordinary acknowledged end-turn path.
    function skipRound( _actor, _tactical, _time, _const )
    {
        if (!this.submit("turn",_actor,null,null,_tactical,_const)) return false;
        this.m.SkipRound=_time.getRound();
        return true;
    },

    function localInput( _tactical )
    {
        local ctx=this.m.Ctx;
        if (ctx == null || this.m.Stopped || this.m.Failed || this.m.AI != null ||
            this.m.Channel.m.Flight != null || this.m.Controls.pending() != null ||
            _tactical.Entities.isCombatFinished()) return false;
        local actor=_tactical.TurnSequenceBar.getActiveEntity();
        return actor != null && ctx.Gate.canLocalOrder(actor,actor,ctx.Gate.m.LastEpoch);
    },

    function tick( _root, _tactical, _time, _const, _runAI, _seed, _testSwing=null )
    {
        local ctx=this.m.Ctx;
        if (ctx == null || this.m.Stopped || this.m.Failed) return null;
        local gate=ctx.Gate, actor=_tactical.TurnSequenceBar.getActiveEntity();
        try
        {
            if (this.m.AI != null)
            {
                local done=this.m.AI.update(_root,_tactical,_time,_const,_runAI,_seed);
                if (done != null)
                {
                    local pilot=this.m.AI.m.DaggerPilot;
                    if(pilot!=null&&!this.advanceEnemyWitness(ctx,pilot.m.PassiveCasualty,pilot.m.NativeCasualties))
                        throw "scoped-driver-unconfirmed-casualty";
                    this.m.AI=null;
                    return { Kind="enemy", After=done };
                }
                return null;
            }
            if (this.m.Channel.m.Flight != null || (actor != null && gate.ownerOf(actor.getID()) != null &&
                !_tactical.Entities.isCombatFinished()))
            {
                if (this.m.SkipRound != null && this.m.SkipRound != _time.getRound()) this.m.SkipRound=null;
                if (this.m.SkipRound != null && this.localInput(_tactical))
                    this.submit("turn",actor,null,null,_tactical,_const);
                local seed=_root.coopNativeSessionSeed();
                local swing=_testSwing == null ? function(order){_seed("BB-COOP-ACTION:"+seed+":"+order);} : _testSwing;
                local result=this.m.Channel.tick(_root,_tactical,_const,_time,swing);
                if (result != null && result.Kind == "swap")
                {
                    if (this.m.Swaps.len() >= 512) throw "scoped-swap-history-limit";
                    local q=result.Order.Query, p=result.After;
                    this.m.Swaps.push({Owner=q.Owner, Slot=q.Slot, Bag=q.Skill, Before=p.Spare, After=p.Main});
                }
                if (result != null && result.Kind == "bandage")
                {
                    if (this.m.Swaps.len() >= 512) throw "scoped-gear-history-limit";
                    local q=result.Order.Query, p=result.After, row=this.m.Controls.ownRow(q.Actor);
                    if(row==null || !("WorldActorId" in row) || row.WorldActorId==0)
                        throw "scoped-bandage-owner-not-settled";
                    this.m.Swaps.push({Kind="bandage",Owner=q.Owner,Slot=q.Slot,ActorID=row.WorldActorId,
                        Bag=p.SourceIndex,Token=p.SourceToken});
                }
                if (result != null && result.Kind == "net")
                {
                    if (this.m.Swaps.len() >= 512) throw "scoped-gear-history-limit";
                    local q=result.Order.Query, p=result.After, row=this.m.Controls.ownRow(q.Actor);
                    if(row==null || !("WorldActorId" in row) || row.WorldActorId==0)
                        throw "scoped-net-owner-not-settled";
                    this.m.Swaps.push({Kind="net",Owner=q.Owner,Slot=q.Slot,ActorID=row.WorldActorId,
                        Token=p.SourceToken,Item=p.SourceItem});
                }
                return result;
            }
            if (actor == null || _tactical.Entities.isCombatFinished()) return null;
            local enemy=null;
            foreach (row in ctx.Enemies)
                if (row.Actor != null && row.Actor.isAlive() && row.Actor.isPlacedOnMap() &&
                    row.Actor.getID() == actor.getID())
                {
                    if (enemy != null) throw "scoped-driver-ambiguous-enemy";
                    enemy=row.Actor;
                }
            if (enemy == null) throw "scoped-driver-unregistered-actor";
            this.m.AI=this.new("scripts/coop_scoped_ai_turn");
            if (!this.m.AI.configure({ Role=ctx.Role, Battle=ctx.Battle, Enemy=enemy, Epoch=gate.m.LastEpoch,
                Rows=("EnemyWitnessRows" in ctx?ctx.EnemyWitnessRows:ctx.Rows), Gate=gate, Enemies=ctx.Enemies,
                BeforeEnemyRelease=("BeforeEnemyRelease" in ctx?ctx.BeforeEnemyRelease:null),
                HostActionJournalV1=("HostActionJournalV1" in ctx && ctx.HostActionJournalV1==true),
                NextEnemyRosterQA=("NextEnemyRosterQA" in ctx?ctx.NextEnemyRosterQA:null),
                ProjectileAmmoQA=("ProjectileAmmoQA" in ctx && ctx.ProjectileAmmoQA),
                    ProjectileWindupQA=("ProjectileWindupQA" in ctx && ctx.ProjectileWindupQA),
                    ArsenalEnemyUtilityQA=("ArsenalEnemyUtilityQA" in ctx && ctx.ArsenalEnemyUtilityQA),
                    ArsenalEnemyHeavyQA=("ArsenalEnemyHeavyQA" in ctx && ctx.ArsenalEnemyHeavyQA),
                    ArsenalNomadSlingQA=("ArsenalNomadSlingQA" in ctx && ctx.ArsenalNomadSlingQA),
                    ArsenalEnemyRingQA=("ArsenalEnemyRingQA" in ctx && ctx.ArsenalEnemyRingQA),
                    ArsenalEnemySplitAxeQA=("ArsenalEnemySplitAxeQA" in ctx && ctx.ArsenalEnemySplitAxeQA),
                    ArsenalEnemyShatterQA=("ArsenalEnemyShatterQA" in ctx && ctx.ArsenalEnemyShatterQA),
                    ArsenalEnemyCascadeQA=("ArsenalEnemyCascadeQA" in ctx && ctx.ArsenalEnemyCascadeQA),
                    EnemyPerkQA=("EnemyPerkPlanQA" in ctx?ctx.EnemyPerkPlanQA(actor):null),
                RecoverRaidAI="RecoverRaidAI" in ctx && ctx.RecoverRaidAI,
                CompareEnemyReactions="CompareEnemyReactions" in ctx && ctx.CompareEnemyReactions,
                EnemyFallRecovery="EnemyFallRecovery" in ctx && ctx.EnemyFallRecovery })) throw "scoped-driver-cannot-start-ai";
            return null;
        }
        catch (e)
        {
            this.m.Failed=true;
            this.stop(_root);
            throw e;
        }
    },

    // Called only after the authority turn and its release are acknowledged.
    // The full ownership roster stays fixed. The following enemy's witness
    // excludes only the exact casualty already witnessed by both peers.
    function advanceEnemyWitness( ctx, casualty, recorded=null )
    {
        local proofs={};
        if(recorded!=null)foreach(key,fall in recorded)proofs[key]<-fall;
        if(casualty!=null){
            if(casualty.Row==null)return false;
            local key=casualty.Row.Company+":"+casualty.Slot;
            if(key in proofs)return false;
            proofs[key]<-casualty;
        }
        if(proofs.len()==0)return true;
        foreach(key,fall in proofs)
            if(!fall.Confirmed||fall.Actor==null||fall.Actor.isAlive()||fall.Row==null||
               fall.Row.Actor!=fall.Actor||fall.Slot!=fall.Row.Slot||
               key!=fall.Row.Company+":"+fall.Row.Slot)return false;
        local source="EnemyWitnessRows" in ctx?ctx.EnemyWitnessRows:ctx.Rows,next=[],seen={};
        if(source==null)return false;
        foreach(row in source){
            local key=row.Company+":"+row.Slot;
            if(key in proofs){
                if(key in seen||row.Actor!=proofs[key].Actor)return false;
                seen[key]<-true;continue;
            }
            if(row.Actor==null||!row.Actor.isAlive())return false;
            next.push(row);
        }
        if(seen.len()!=proofs.len())return false;
        if("EnemyWitnessRows" in ctx)ctx.EnemyWitnessRows=next;
        else ctx.EnemyWitnessRows<-next;
        return true;
    }

    function stop( _root )
    {
        if (this.m.Stopped || this.m.Input == null) return;
        this.m.Controls.m.Step.stop();
        if("CoopScopedGuestAiRoute" in _root&&this.m.Ctx!=null&&
           _root.CoopScopedGuestAiRoute.Battle==this.m.Ctx.Battle)
            _root.CoopScopedGuestAiRoute.Close();
        if("CoopScopedNativeRecoilEnd" in _root&&this.m.Ctx!=null&&
           _root.CoopScopedNativeRecoilEnd.Battle==this.m.Ctx.Battle)
            _root.CoopScopedNativeRecoilEnd.Close();
        if(this.m.AI!=null&&this.m.AI.m.DaggerPilot!=null)
        {
            local pilot=this.m.AI.m.DaggerPilot,move=pilot.m.Move;
            if(move!=null&&"Close" in move&&move.Close!=null)move.Close();
            if("CoopScopedHostAiMotion" in _root&&_root.CoopScopedHostAiMotion==pilot)
                delete _root.CoopScopedHostAiMotion;
        }
        local f=this.m.Input;
        if ("CoopQAMoveIntent" in _root && _root.CoopQAMoveIntent == f.Move) delete _root.CoopQAMoveIntent;
        if ("CoopQAEndTurnIntent" in _root && _root.CoopQAEndTurnIntent == f.Turn) delete _root.CoopQAEndTurnIntent;
        if ("CoopScopedAttackIntent" in _root && _root.CoopScopedAttackIntent == f.Hit) delete _root.CoopScopedAttackIntent;
        if ("CoopScopedRetreatIntent" in _root && _root.CoopScopedRetreatIntent == f.Retreat) delete _root.CoopScopedRetreatIntent;
        this.m.Stopped=true;
    }
};
