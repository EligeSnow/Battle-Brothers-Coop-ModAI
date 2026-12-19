// Opt-in native pilot. Activating only in the disposable dagger regression
// keeps unmapped NPC moves, delayed effects, and deaths out of public builds.
this.coop_scoped_ai_dagger_pilot <- {
    m={Gate=null,Ctx=null,Calculator=null,Chan=null,Queue=null,Count=0,End=false,Last=null,Before=null,Counter=null,CounterCount=0},

    function setup(c,seed,k)
    {
        local a=c.Enemy;
        if(!a.isAlive() || a.getSkills().getSkillByID("actives.stab")==null ||
           a.getSkills().getSkillByID("actives.puncture")==null)return false;
        local calc=this.new("scripts/coop_scoped_ai_dagger_replay");
        local chan=this.new("scripts/coop_scoped_ai_authority_channel");
        if(!chan.setup(c.Role,seed,c.Battle,c.Epoch,c.EnemySlot))throw "dagger-pilot-channel-init";
        this.m.Ctx=c;this.m.Gate=k;this.m.Calculator=calc;this.m.Chan=chan;this.m.Queue=[];
        this.m.Before=this.turnState();
        this.m.Last=this.m.Before;
        return true;
    },

    function actorState(a)
    {
        if(a==null || !a.isAlive() || !a.isPlacedOnMap())throw "dagger-pilot-unmapped-fall";
        local k=this.m.Gate, tile=a.getTile().SquareCoords;
        local effects=[];
        foreach(s in a.getSkills().m.Skills)
        {
            local id=s.getID();
            if(id.find("effects.")==0 || id.find("injury.")==0)effects.push(id.slice(id.find(".")+1));
        }
        effects.sort();
        local v=""+tile.X+":"+tile.Y+":"+a.getActionPoints()+":"+a.getFatigue()+":"+
          a.getHitpoints().tointeger()+":"+a.getArmor(k.BodyPart.Head).tointeger()+":"+
          a.getArmor(k.BodyPart.Body).tointeger()+":"+a.getMoraleState();
        foreach(id in effects)v+=":"+id;
        return v;
    },

    function turnState()
    {
        local c=this.m.Ctx, s=this.actorState(c.Enemy);
        foreach(r in c.Rows)s+="|"+r.Company+":"+r.Slot+":"+this.actorState(r.Actor);
        return s;
    },

    function stamp(s)
    {
        local sum=0;
        foreach(ch in s)sum=(sum*31+ch)%65521;
        return sum;
    },

    function facts()
    {
        local a=this.m.Ctx.Enemy;
        return {AP=a.getActionPoints().tointeger(),Fat=a.getFatigue().tointeger(),Stamp=this.stamp(this.turnState())};
    },

    function pairState(target)
    {
        return this.actorState(this.m.Ctx.Enemy)+":"+this.actorState(target);
    },

    function at(tile)
    {
        if(tile==null || !tile.IsOccupiedByActor)return null;
        local actor=tile.getEntity();
        foreach(r in this.m.Ctx.Rows)
            if(r.Actor!=null && r.Actor.getID()==actor.getID())return r;
        return null;
    },

    function canCounter(target,skill)
    {
        local a=this.m.Ctx.Enemy;
        return target.getCurrentProperties().IsRiposting && !skill.isIgnoringRiposte() &&
            !a.isAlliedWith(target) && a.getTile().getDistanceTo(target.getTile())==1 &&
            target.getSkills().getAttackOfOpportunity()!=null;
    },

    // Actor.onMissed schedules a bound onRiposte closure. Restore the actor
    // slot immediately; the one scheduled closure still points to this packet.
    function daggerCall(root,target,skill,invoke,tape=null)
    {
        local m=this.m, me=this, counter=null;
        if(this.canCounter(target.Actor,skill))
        {
            if(m.Counter!=null)throw "dagger-pilot-overlapping-counter";
            local old=target.Actor.onRiposte;
            counter={Row=target,Original=old,Info=null};
            m.Counter=counter;
            target.Actor.onRiposte=function(info){
                if(counter.Info!=null || me.m.Counter!=counter)throw "dagger-pilot-counter-duplicate";
                counter.Info=info;
                if(me.m.Ctx.Role=="party_A")me.captureCounter(root,counter);
            };
        }
        local result=null;
        try{result=m.Calculator.run(root.Math,invoke,tape);}
        catch(e){if(counter!=null)target.Actor.onRiposte=counter.Original;throw e;}
        if(counter!=null)
        {
            target.Actor.onRiposte=counter.Original;
            if(result.Result)m.Counter=null;
        }
        return result;
    },

    function nativeCounter(root,counter,tape=null)
    {
        local m=this.m, info=counter.Info, defender=counter.Row.Actor, attacker=m.Ctx.Enemy;
        if(info==null || info.User.getID()!=defender.getID() || info.Skill==null ||
           info.TargetTile==null || !info.TargetTile.IsOccupiedByActor ||
           info.TargetTile.getEntity().getID()!=attacker.getID())
            throw "dagger-pilot-counter-identity";
        local s=info.Skill, saved=s.useForFree, observed=null;
        s.useForFree=function(tile){
            if(observed!=null)throw "dagger-pilot-counter-multiple";
            observed=saved.call(s,tile);
            return observed;
        };
        local value=null;
        try{value=m.Calculator.run(root.Math,@() counter.Original.call(defender,info),tape);}
        catch(e){s.useForFree=saved;throw e;}
        s.useForFree=saved;
        if(typeof observed!="bool")throw "dagger-pilot-counter-did-not-run";
        value.Result=observed;
        return value;
    },

    function captureCounter(root,counter)
    {
        local m=this.m, r=counter.Row, before=this.pairState(r.Actor);
        if(m.Last!=this.turnState()||m.Counter!=counter)throw "dagger-pilot-counter-host-baseline";
        local result=this.nativeCounter(root,counter);
        local after=this.pairState(r.Actor), facts=this.facts(), skill=counter.Info.Skill.getID();
        local wire=m.Calculator.envelope(skill,r.Company,r.Slot,before,after,result.Tape,result.Result,true);
        if(wire==null)throw "dagger-pilot-counter-wire";
        m.Last=this.turnState();
        m.Counter=null;
        ++m.Count;++m.CounterCount;
        m.Queue.push({Kind="riposte",Wire=wire,Facts=facts});
        this.logInfo("BB_COOP_HOST_AI_DAGGER_CAPTURE epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+skill+" hit="+result.Result+" before="+before+" after="+after+" kind=riposte");
    },

    function applyCounter(root,d)
    {
        local m=this.m,c=m.Counter;
        if(c==null || c.Row.Company!=d.Owner || c.Row.Slot!=d.Slot)throw "dagger-pilot-counter-guest-identity";
        if(c.Info==null)return null;
        if(c.Info.Skill.getID()!=d.Skill || this.pairState(c.Row.Actor)!=d.Before)
            throw "dagger-pilot-counter-guest-baseline";
        local result=this.nativeCounter(root,c,d.Tape), after=this.pairState(c.Row.Actor);
        if(result.Result!=d.Result || after!=d.After)throw "dagger-pilot-counter-guest-state";
        m.Counter=null;
        ++m.Count;++m.CounterCount;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_REPLAY epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+d.Skill+" hit="+d.Result+" before="+d.Before+" after="+after+" kind=riposte guestThink=0");
        return this.facts();
    },

    function capture(root,skill,old,tile,free)
    {
        local m=this.m, t=this.at(tile);
        if(t==null || free || m.Last!=this.turnState() ||
          m.Queue.len()>=8 || !t.Actor.isAlive() || !skill.isUsable() || !skill.isAffordable())
            throw "dagger-pilot-unmapped-host-action";
        local before=this.pairState(t.Actor);
        local result=this.daggerCall(root,t,skill,@() old.call(skill,tile,free));
        local after=this.pairState(t.Actor), facts=this.facts();
        local wire=m.Calculator.envelope(skill.getID(),t.Company,t.Slot,before,after,result.Tape,result.Result);
        if(wire==null || before==after)throw "dagger-pilot-invalid-native-result";
        m.Last=this.turnState();
        m.Queue.push({Kind="skill",Wire=wire,Facts=facts});
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_CAPTURE epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+skill.getID()+" hit="+result.Result+" before="+before+" after="+after);
        return result.Result;
    },

    function runHost(root,runAI)
    {
        local a=this.m.Ctx.Enemy, rows=[], me=this;
        // Install on the exact native instances for one synchronous engine tick.
        // No base game files are patched and no behaviour scores are changed.
        try
        {
            foreach(id in ["actives.stab","actives.puncture"])
            {
                local skill=a.getSkills().getSkillByID(id), old=skill.use;
                rows.push({Skill=skill,Original=old});
                skill.use=function(tile,free=false){return me.capture(root,skill,old,tile,free);};
            }
            runAI();
        }
        catch(e){foreach(x in rows)x.Skill.use=x.Original;throw e;}
        foreach(x in rows)x.Skill.use=x.Original;
        local now=this.turnState();
        if(this.m.Last!=now)
        {
            local before=this.m.Calculator.split(this.m.Last,"|"), after=this.m.Calculator.split(now,"|"), count=0;
            for(local i=0;i<before.len() && i<after.len();++i)
                if(before[i]!=after[i] && ++count<=6)
                    this.logWarning("BB_COOP_HOST_AI_DAGGER_UNRECORDED epoch="+this.m.Ctx.Epoch+
                        " row="+i+" finished="+a.getAIAgent().isFinished()+" from="+before[i]+" to="+after[i]);
            throw "dagger-pilot-host-unrecorded-change";
        }
    },

    function project(root,k,p)
    {
        local m=this.m;
        if(k=="finish")
        {
            if(p!="done:"+m.Count || m.Counter!=null)return null;
            return this.facts();
        }
        if(k!="skill" && k!="riposte")return null;
        local d=m.Calculator.decode(p,k=="riposte");
        if(d==null)return null;
        if(k=="riposte")
        {
            local self=this;
            if(m.Counter==null)throw "dagger-pilot-guest-counter-not-scheduled";
            return {Poll=@() self.applyCounter(root,d)};
        }
        local a=m.Ctx.Enemy, target=null;
        foreach(r in m.Ctx.Rows)
            if(r.Company==d.Owner && r.Slot==d.Slot){if(target!=null)return null;target=r;}
        if(target==null || !target.Actor.isAlive() || this.pairState(target.Actor)!=d.Before)return null;
        local sk=a.getSkills().getSkillByID(d.Skill);
        if(sk==null || !sk.isUsable() || !sk.isAffordable())return null;
        local result=this.daggerCall(root,target,sk,@() sk.use(target.Actor.getTile(),false),d.Tape);
        if(result.Result!=d.Result || this.pairState(target.Actor)!=d.After)return null;
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_REPLAY epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+d.Skill+" hit="+d.Result+" before="+d.Before+" after="+d.After+" guestThink=0");
        return this.facts();
    },

    function tick(root,runAI)
    {
        local m=this.m, c=m.Ctx, chan=m.Chan;
        if(chan.readyToRelease())return chan.pollRelease(root);
        if(c.Role=="party_B")
        {
            local self=this;
            chan.guestPoll(root,@(k,p) self.project(root,k,p));
            return false;
        }
        if(chan.m.Pending!=null){chan.hostPoll(root);return false;}
        if(m.Queue.len()>0)
        {
            local q=m.Queue.remove(0), v=q.Facts;
            if(!chan.hostQueue(q.Kind,q.Wire,v.AP,v.Fat,v.Stamp))throw "dagger-pilot-send";
            return false;
        }
        if(!m.End && m.Counter==null)
        {
            this.runHost(root,runAI);
            if(c.Enemy.getAIAgent().isFinished() && m.Counter==null)
            {
                m.End=true;
                m.Queue.push({Kind="finish",Wire="done:"+m.Count,Facts=this.facts()});
            }
        }
        return false;
    }
};