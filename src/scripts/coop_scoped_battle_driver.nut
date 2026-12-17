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
        this.m.Ctx=_ctx;
        this.m.Controls=controls;
        this.m.Channel=channel;
        this.m.Swaps=[];
        local me=this;
        local move=function(actor,tile){return me.submit("move",actor,tile,null,_tactical,_const);};
        local finish=function(actor){return me.submit("turn",actor,null,null,_tactical,_const);};
        local hit=function(actor,tile,skill){return me.submit("melee",actor,tile,skill,_tactical,_const);};
        local retreat=function(actor){return me.submit("retreat",actor,null,null,_tactical,_const);};
        this.m.Input={ Move=move, Turn=finish, Hit=hit, Retreat=retreat };
        if (controls.m.Retreat != null) _root.CoopScopedRetreatIntent <- retreat;
        _root.CoopQAMoveIntent <- move;
        _root.CoopQAEndTurnIntent <- finish;
        _root.CoopScopedAttackIntent <- hit;
        return true;
    },

    function submit( _kind, _actor, _tile, _skill, _tactical, _const )
    {
        if (!this.localInput(_tactical)) return false;
        return this.m.Channel.choose(_kind,_actor,_tile,_skill,_tactical,_const);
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
                Rows=ctx.Rows, Gate=gate, Enemies=ctx.Enemies,
                RecoverRaidAI="RecoverRaidAI" in ctx && ctx.RecoverRaidAI })) throw "scoped-driver-cannot-start-ai";
            return null;
        }
        catch (e)
        {
            this.m.Failed=true;
            this.stop(_root);
            throw e;
        }
    },

    function stop( _root )
    {
        if (this.m.Stopped || this.m.Input == null) return;
        this.m.Controls.m.Step.stop();
        local f=this.m.Input;
        if ("CoopQAMoveIntent" in _root && _root.CoopQAMoveIntent == f.Move) delete _root.CoopQAMoveIntent;
        if ("CoopQAEndTurnIntent" in _root && _root.CoopQAEndTurnIntent == f.Turn) delete _root.CoopQAEndTurnIntent;
        if ("CoopScopedAttackIntent" in _root && _root.CoopScopedAttackIntent == f.Hit) delete _root.CoopScopedAttackIntent;
        if ("CoopScopedRetreatIntent" in _root && _root.CoopScopedRetreatIntent == f.Retreat) delete _root.CoopScopedRetreatIntent;
        this.m.Stopped=true;
    }
};
