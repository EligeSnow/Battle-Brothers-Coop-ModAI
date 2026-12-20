// Opt-in native pilot. Activating only in the disposable dagger regression
// keeps unmapped NPC moves, delayed effects, and deaths out of public builds.
this.coop_scoped_ai_dagger_pilot <- {
    m={Gate=null,Ctx=null,Calculator=null,Chan=null,Queue=null,Count=0,End=false,WaitRequested=false,Last=null,Before=null,Counter=null,CounterCount=0,Skills=null,MoveKit=null,EntryKit=null,RouteKit=null,MotionFault=null,RouteFacts=null,Move=null,Tactical=null,Time=null,Ranged=null,Impact=null,ImpactCount=0,WindupEnabled=false,NomadSling=null,EnemyRing=null,LastNativeRing=null,EnemyShatter=null,PendingShatter=null,LastNativeShatter=null,EnemyCascade=null,PendingCascade=null,LastNativeCascade=null,EnemyPassive=null,PendingPassive=null,LastNativePassive=null,PassiveCasualty=null,NativeCasualties=null,FinishFacts=null,Windup=null,WindupCount=0},

    function setup(c,seed,k,allowHammer=false)
    {
        local a=c.Enemy;
        if(!a.isAlive())return false;
        local list=a.getSkills(), allowed=[];
        local calc=this.new("scripts/coop_scoped_ai_dagger_replay");
        calc.ExtraSync=allowHammer;
        if(allowHammer)
        {
            foreach(id in ["actives.stab","actives.puncture"])
                if(list.getSkillByID(id)!=null)allowed.push(id);
            foreach(id in calc.extraSkills())
                if(list.getSkillByID(id)!=null)allowed.push(id);
            if("ArsenalEnemyHeavyQA" in c&&c.ArsenalEnemyHeavyQA==true)
            {
                local main=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand),id=null;
                if(main!=null)
                {
                    if(main.getID()=="weapon.greatsword")id="actives.overhead_strike";
                    else if(main.getID()=="weapon.two_handed_wooden_flail")id="actives.pound";
                }
                if(id!=null&&list.getSkillByID(id)!=null)
                {
                    local stock=this.new("scripts/coop_ability_origin").capture(a,id,k.ItemSlot,"equip");
                    if(stock==null||stock.Item!=main)return false;
                    calc.EnemyHeavySync=true;allowed.push(id);
                }
            }
            if("ArsenalEnemyRingQA" in c&&c.ArsenalEnemyRingQA==true&&list.getSkillByID("actives.round_swing")!=null)
            {
                local main=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand),
                    witness=this.new("scripts/coop_arsenal_enemy_area_witness_qa");
                if(witness.exactWeapon("actives.round_swing",main))
                {
                    this.m.EnemyRing=witness;
                    calc.EnemyRingSync=true;
                    allowed.push("actives.round_swing");
                }
            }
            if("ArsenalEnemySplitAxeQA" in c&&c.ArsenalEnemySplitAxeQA==true&&list.getSkillByID("actives.split_axe")!=null)
            {
                local main=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand),
                    witness=this.new("scripts/coop_arsenal_enemy_area_witness_qa");
                if(witness.exactWeapon("actives.split_axe",main))
                {
                    this.m.EnemyRing=witness;
                    calc.EnemySplitAxeSync=true;
                    allowed.push("actives.split_axe");
                }
            }
            if("ArsenalEnemyShatterQA" in c&&c.ArsenalEnemyShatterQA==true&&list.getSkillByID("actives.shatter")!=null)
            {
                local main=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand),
                    witness=this.new("scripts/coop_arsenal_enemy_shatter_receipt_qa");
                if(main!=null&&witness.Allowed.find(main.getID())!=null)
                {
                    this.m.EnemyShatter=witness;
                    calc.EnemyShatterSync=true;
                    allowed.push("actives.shatter");
                }
            }
            if("ArsenalEnemyCascadeQA" in c&&c.ArsenalEnemyCascadeQA==true&&list.getSkillByID("actives.cascade")!=null)
            {
                local main=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand);
                if(main!=null&&main.getID()=="weapon.named_three_headed_flail")
                {
                    this.m.EnemyCascade=this.new("scripts/coop_arsenal_named_cascade_replay_qa");
                    calc.EnemyCascadeSync=true;
                    allowed.push("actives.cascade");
                }
            }
            if("EnemyPerkQA" in c&&c.EnemyPerkQA!=null)
            {
                local p=c.EnemyPerkQA,w=a.getItems().getItemAtSlot(k.ItemSlot.Mainhand);
                if(p.Actor!=a||!list.hasSkill(p.Perk)||w==null||w.getID()!=p.Weapon||
                    list.getSkillByID(p.Skill)==null||
                    (p.Perk!="perk.shield_bash"&&p.Perk!="perk.devastating_strikes"&&p.Perk!="perk.sundering_strikes"&&p.Perk!="perk.battle_flow"))
                    return false;
                this.m.EnemyPassive=p;
                calc.EnemyPassiveSkill=p.Skill;
                // The known QA kill can trigger many native death rolls.
                // Keep the existing capped codec and leave all other turns at 256.
                calc.LargeFixtureTape=p.Perk=="perk.battle_flow"&&p.Skill=="actives.chop"&&
                    p.Weapon=="weapon.orc_axe"&&p.Company=="party_A"&&p.TargetSlot==56;
                if(allowed.find(p.Skill)==null)allowed.push(p.Skill);
            }
            if("ArsenalEnemyUtilityQA" in c && c.ArsenalEnemyUtilityQA==true&&list.getSkillByID("actives.disarm")!=null)
            {
                local proof=this.new("scripts/coop_arsenal_disarm_evidence_qa");
                if(proof.captureSource(a,k.ItemSlot)!=null)
                {
                    calc.EnemyUtilitySync=true;
                    allowed.push("actives.disarm");
                }
            }
            local journal="HostActionJournalV1" in c&&c.HostActionJournalV1==true;
            if(journal){this.m.NativeCasualties={};calc.JournalSynchronousTape=true;}
            if(journal&&list.getSkillByID("actives.cleave")!=null&&allowed.find("actives.cleave")==null){
                calc.CleaveSync=true;
                allowed.push("actives.cleave");
            }
            if(journal&&list.getSkillByID("actives.bash")!=null&&allowed.find("actives.bash")==null){
                calc.BashSync=true;
                allowed.push("actives.bash");
            }
            this.m.MoveKit=this.new(journal?"scripts/coop_scoped_ai_move":"scripts/coop_scoped_ai_move_qa");
            if(journal){
                this.m.EntryKit=this.new("scripts/coop_native_spearwall_entry_lease");
                this.m.RouteKit=this.new("scripts/coop_scoped_ai_route");
            }
            if("ProjectileAmmoQA" in c && c.ProjectileAmmoQA)
            {
                calc.RangedSync=true;
                this.m.Ranged=this.new("scripts/coop_arsenal_projectile_stock_witness_qa");
                this.m.WindupEnabled=("ProjectileWindupQA" in c && c.ProjectileWindupQA==true);
                calc.AimedSync=this.m.WindupEnabled;
                this.m.Ranged.m.Aimed=this.m.WindupEnabled;
                if("ArsenalNomadSlingQA" in c&&c.ArsenalNomadSlingQA==true&&
                    list.getSkillByID("actives.sling_stone")!=null)
                {
                    local witness=this.new("scripts/coop_arsenal_sling_origin_qa"),state=witness.capture(a,k.ItemSlot);
                    if(state==null||state.Id!="weapon.nomad_sling")return false;
                    this.m.NomadSling=witness;
                    this.m.WindupEnabled=true;
                    calc.NomadSlingSync=true;
                }
                foreach(id in calc.rangedSkills())if(list.getSkillByID(id)!=null)allowed.push(id);
            }
        }
        else if(list.getSkillByID("actives.stab")!=null && list.getSkillByID("actives.puncture")!=null)
            allowed.extend(["actives.stab","actives.puncture"]);
        if(allowed.len()==0)return false;
        this.m.Skills=allowed;
        local chan=this.new("scripts/coop_scoped_ai_authority_channel");
        if(!chan.setup(c.Role,seed,c.Battle,c.Epoch,c.EnemySlot,this.m.Ranged!=null,this.m.WindupEnabled))throw "dagger-pilot-channel-init";
        this.m.Ctx=c;this.m.Gate=k;this.m.Calculator=calc;this.m.Chan=chan;this.m.Queue=[];
        this.m.Before=this.turnState();
        this.m.Last=this.m.Before;
        return true;
    },

    function actorState(a,row=null)
    {
        if(a==null || !a.isAlive() || !a.isPlacedOnMap())
        {
            local falls=this.m.NativeCasualties;
            if(falls!=null&&a!=null&&!a.isAlive()){
                foreach(k,entry in falls){
                    if(entry.Confirmed&&entry.Actor==a&&
                       (row==null||(entry.Row.Company==row.Company&&entry.Slot==row.Slot)))
                        return "down:"+entry.X+":"+entry.Y+":"+entry.Slot;
                }
            }
            local c=this.m.PassiveCasualty;
            // Capture verified the exact live object before its native kill and
            // confirmed the callback and death before creating this one token.
            // Roster snapshots compare the stable company slot, not a stale proxy.
            if(c!=null&&c.Confirmed&&row!=null&&row.Company=="party_A"&&
                row.Slot==c.Slot&&a!=null&&!a.isAlive())
                return "down:"+c.X+":"+c.Y+":"+c.Slot;
            throw "dagger-pilot-unmapped-fall row="+(row==null?"none":row.Company+":"+row.Slot)+
                " actor="+(a==null?"null":a.isAlive()?"alive-unplaced":"dead")+
                " casualty="+(c==null?"none":c.Slot+":"+c.Confirmed);
        }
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
        foreach(r in c.Rows)s+="|"+r.Company+":"+r.Slot+":"+this.actorState(r.Actor,r);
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

    function pairState(target,row=null)
    {
        return this.actorState(this.m.Ctx.Enemy)+":"+this.actorState(target,row);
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
        local journal=("HostActionJournalV1" in m.Ctx&&m.Ctx.HostActionJournalV1==true)||
            ("CoopArsenalFocusedEnemyFiveQA" in root&&root.CoopArsenalFocusedEnemyFiveQA==true),last=null;
        local trace=journal?function(s){last=s;}:null;
        try{result=m.Calculator.run(root.Math,invoke,tape,trace,journal);}
        catch(e){
            if(counter!=null)target.Actor.onRiposte=counter.Original;
            if(journal&&last!=null)throw e+" "+last;
            throw e;
        }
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

    function motionHook(c){
        return "HostActionJournalV1" in c&&c.HostActionJournalV1==true?
            "CoopScopedHostAiMotion":"CoopScopedHostAiMotionQA";
    },

    function ownsMotion(actor)
    {
        local m=this.m,c=m.Ctx;
        return m.MoveKit!=null && c!=null && c.Role=="party_A" && actor!=null &&
          actor.getID()==c.Enemy.getID() && c.Gate.m.LastEpoch==c.Epoch && c.Gate.m.BattleId==c.Battle;
    },

    function stopNativeMotion(reason)
    {
        local m=this.m;
        m.MotionFault=reason;
        if(m.Move!=null&&"Close" in m.Move&&m.Move.Close!=null)m.Move.Close();
        return false;
    },

    function recordPlainRoute(actor,to,level,original,from)
    {
        local m=this.m,v=m.Move,w=m.RouteKit,p=w.pointOf(to);
        if(p==null)return this.stopNativeMotion("scoped-ai-route-coordinate");
        if(v==null)
        {
            if(m.Last!=this.turnState())return this.stopNativeMotion("scoped-ai-route-before");
            local r=w.start(w.pointOf(from),actor.getActionPoints(),actor.getFatigue());
            if(r==null)return this.stopNativeMotion("scoped-ai-route-open");
            v={Route=r,From=from,Before=m.Last,At=m.Time.getRealTimeF(),Close=null};
        }
        local r=v.Route;
        if(r.Path.len()>=w.Limit)return this.stopNativeMotion("scoped-ai-route-too-many-steps");
        local ok=original.call(actor,to,level);
        if(!ok)return false;
        if(!w.append(r,p,level,actor.getActionPoints(),actor.getFatigue(),true))
            return this.stopNativeMotion("scoped-ai-route-stock-cost");
        m.Move=v;
        return true;
    },

    function finishPlainRoute(a,v)
    {
        local m=this.m,w=m.RouteKit,r=v.Route,to=a.getTile();
        if(a.isPlayingRenderAnimation())return false;
        local route=w.finish(r,w.pointOf(to),a.getActionPoints(),a.getFatigue());
        if(route==null)throw "scoped-ai-route-final-state";
        local after=this.turnState(),wire=null;
        if(r.Path.len()==1&&r.Path[0].Level==0)
            wire="MV1~"+m.MoveKit.point(v.From)+","+m.MoveKit.point(to)+"~"+v.Before+"~"+after;
        else {
            wire="MR1~"+v.Before+"~"+after+"~"+route;
            m.RouteFacts={Legs=r.Path.len(),X=to.SquareCoords.X,Y=to.SquareCoords.Y,
                AP=a.getActionPoints(),Fat=a.getFatigue(),Path=route};
        }
        m.Last=after;m.Move=null;
        m.Queue.push({Kind="move",Wire=wire,Facts=this.facts()});
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_CAPTURE epoch="+m.Ctx.Epoch+" step="+m.Count+
            " move="+m.MoveKit.point(v.From)+","+m.MoveKit.point(to)+" route="+r.Path.len()+
            " ap="+a.getActionPoints()+" fat="+a.getFatigue());
        return true;
    },

    function motionStarted(actor,tile,level,original)
    {
        local m=this.m, from=actor.getTile();
        if(m.RouteKit!=null)
        {
            if(m.MotionFault!=null)return false;
            local v=m.Move,r=v!=null&&"Route" in v?v.Route:null;
            if(r!=null)
            {
                from=m.Tactical.getTileSquare(r.Last.X,r.Last.Y);
                if(!m.MoveKit.routeLeg(actor,from,tile,m.Ctx,m.Gate,level))
                    return this.stopNativeMotion("scoped-ai-route-unsupported-leg");
                return this.recordPlainRoute(actor,tile,level,original,from);
            }
            if(v==null&&m.MoveKit.routeLeg(actor,from,tile,m.Ctx,m.Gate,level))
                return this.recordPlainRoute(actor,tile,level,original,from);
        }
        local plain=m.Move==null&&level==0&&m.MoveKit.safe(actor,from,tile,m.Ctx,m.Gate);
        local reaction=!plain&&m.Move==null&&level==0&&m.EntryKit!=null?
            m.EntryKit.nominate(actor,from,tile,m.Ctx.Rows,m.Gate):null;
        if(m.Move!=null||level!=0||m.Last!=this.turnState()||(!plain&&reaction==null))
        {
            this.logWarning("BB_COOP_HOST_AI_MOTION_OUTSIDE_SCOPE from="+m.MoveKit.point(from)+
                " to="+m.MoveKit.point(tile)+" level="+level+" existing="+(m.Move!=null));
            if(m.RouteKit!=null)return this.stopNativeMotion("scoped-ai-unsupported-native-travel");
            throw "scoped-ai-unsupported-native-travel";
        }
        local before=m.Last,ap=actor.getActionPoints(),fat=actor.getFatigue(),cost=0,close=null,r=null;
        if(reaction!=null){
            cost=this.reactionCondition(actor);
            close=m.EntryKit.arm(reaction,this.getroottable(),m.Gate,m.Calculator,null,true,m.Ctx.Battle);
            if(close==null)throw "scoped-ai-cannot-arm-entry-reaction";
        }
        try{
            r=original.call(actor,tile,level);
            if(r&&(actor.getActionPoints()>=ap||actor.getFatigue()<=fat))throw "scoped-ai-invalid-native-travel-cost";
        }catch(e){if(close!=null)close();throw e;}
        if(r)
        {
            m.Move={From=from,To=tile,Before=before,At=m.Time.getRealTimeF(),AP=actor.getActionPoints(),Fat=actor.getFatigue(),
                    Entry=reaction,BeforeCondition=cost,Close=close};
            this.logInfo("BB_COOP_HOST_AI_MOTION_BEGIN from="+m.MoveKit.point(from)+" to="+m.MoveKit.point(tile)+
                " ap="+ap+":"+m.Move.AP+" fat="+fat+":"+m.Move.Fat);
        }
        if(!r&&close!=null)close();
        return r;
    },

    function reactionCondition(a)
    {
        local body=this.m.Gate.BodyPart;
        return a.getHitpoints()+a.getArmor(body.Head).tointeger()+a.getArmor(body.Body).tointeger();
    },

    function checkMove()
    {
        local m=this.m,v=m.Move,a=m.Ctx.Enemy;
        if(m.MotionFault!=null)throw m.MotionFault;
        if(v==null)return true;
        if(!a.isAlive()||m.Time.getRealTimeF()-v.At>12.0){
            if(v.Close!=null)v.Close();
            throw "scoped-ai-host-native-travel-timeout";
        }
        local entry="Entry" in v?v.Entry:null;
        if(entry!=null&&entry.Result==true)
        {
            if(entry.Finished==false)throw "scoped-ai-native-recoil-wrong-finish";
            if(entry.Finished==null)return false;
            if(entry.Finished.ID!=v.From.ID||entry.Finished.AP!=a.getActionPoints()||
                entry.Finished.Fat!=a.getFatigue())throw "scoped-ai-native-recoil-finish-state";
        }
        if(m.Tactical.getNavigator().isTravelling(a))return false;
        if("Route" in v)return this.finishPlainRoute(a,v);
        if(entry==null&&a.getTile().ID!=v.To.ID)return false;
        if(entry!=null&&(entry.Result==null||a.isPlayingRenderAnimation()))return false;
        if(v.Close!=null)v.Close();
        local expected=entry!=null&&entry.Result?v.From:v.To;
        if(a.getTile().ID!=expected.ID||a.getActionPoints()!=v.AP||
           (entry==null?a.getFatigue()!=v.Fat:a.getFatigue()<v.Fat)||
           (entry!=null&&((this.reactionCondition(a)<v.BeforeCondition)!=entry.Result)))
            throw "scoped-ai-host-native-travel-another-effect";
        local coords=m.MoveKit.point(v.From)+","+m.MoveKit.point(v.To), after=this.turnState(),
            wire=entry==null?"MV1~"+coords+"~"+v.Before+"~"+after:
                 "MV2~"+coords+"~"+v.Before+"~"+after+"~"+entry.Owner+":"+entry.Slot+":"+
                    (entry.Result?1:0)+"~"+m.Calculator.enc(entry.Tape);
        m.Last=after;m.Move=null;
        m.Queue.push({Kind="move",Wire=wire,Facts=this.facts()});
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_CAPTURE epoch="+m.Ctx.Epoch+" step="+m.Count+" move="+coords+
            " ap="+v.AP+" fat="+v.Fat);
        return true;
    },

    function projectMove(p,root=null)
    {
        local m=this.m,a=m.Ctx.Enemy;
        if(m.MoveKit==null||m.Tactical==null||m.Time==null)return null;
        local f=m.Calculator.split(p,"~");
        if(f.len()==4&&f[0]=="MR1")
        {
            if(root==null||m.RouteKit==null||this.turnState()!=f[1])return null;
            local map=m.Tactical.getMapSize(),kit=m.MoveKit,self=this,t=m.Tactical;
            local expected=m.RouteKit.decode(f[3],m.RouteKit.pointOf(a.getTile()),a.getActionPoints(),a.getFatigue(),
                function(u,v){
                    if(u.X>=map.X||u.Y>=map.Y||v.X>=map.X||v.Y>=map.Y)return false;
                    local from=t.getTileSquare(u.X,u.Y),to=t.getTileSquare(v.X,v.Y);
                    return from!=null&&to!=null&&from.Level==u.Z&&to.Level==v.Z&&
                        kit.routeLeg(a,from,to,m.Ctx,m.Gate,v.Z-u.Z);
                });
            if(expected==null||expected.Path.len()<1)return null;
            local finish=function(){
                ++m.Count;
                m.RouteFacts={Legs=expected.Path.len(),X=expected.Last.X,Y=expected.Last.Y,
                    AP=a.getActionPoints(),Fat=a.getFatigue(),Path=f[3]};
                this.logInfo("BB_COOP_HOST_AI_DAGGER_REPLAY epoch="+m.Ctx.Epoch+" step="+m.Count+
                    " route="+expected.Path.len()+" to="+expected.Last.X+","+expected.Last.Y+
                    " ap="+a.getActionPoints()+" fat="+a.getFatigue()+" guestThink=0");
                return self.facts();
            }.bindenv(this);
            return kit.startRoute(root,t,m.Time,m.Gate,m.Ctx,m.RouteKit,expected,f[2],@() self.turnState(),finish);
        }
        local entry=f.len()==6&&f[0]=="MV2";
        if((!entry&&(f.len()!=4||f[0]!="MV1"))||this.turnState()!=f[2])return null;
        local xy=m.Calculator.split(f[1],","), nums=[];
        if(xy.len()!=4)return null;
        foreach(v in xy){local n=m.Calculator.number(v);if(n==null||n<0||n>127)return null;nums.push(n);}
        local from=a.getTile(),pos=from.SquareCoords,map=m.Tactical.getMapSize();
        if(pos.X!=nums[0]||pos.Y!=nums[1]||nums[2]>=map.X||nums[3]>=map.Y)return null;
        local to=m.Tactical.getTileSquare(nums[2],nums[3]);
        local reaction=null;
        if(entry){
            if(m.EntryKit==null||root==null)return null;
            local id=m.Calculator.split(f[4],":"),plan=m.EntryKit.nominate(a,from,to,m.Ctx.Rows,m.Gate),
                tape=m.Calculator.dec(f[5]);
            if(id.len()!=3||plan==null||tape==null||
               plan.Owner!=id[0]||plan.Slot.tostring()!=id[1]||(id[2]!="0"&&id[2]!="1"))return null;
            reaction={Plan=plan,Hit=id[2]=="1",Arm=@() m.EntryKit.arm(plan,root,m.Gate,m.Calculator,tape,true,m.Ctx.Battle)};
        }else if(!m.MoveKit.safe(a,from,to,m.Ctx,m.Gate))return null;
        local self=this;
        local done=function(){
            ++m.Count;
            this.logInfo("BB_COOP_HOST_AI_DAGGER_REPLAY epoch="+m.Ctx.Epoch+" step="+m.Count+
                " move="+f[1]+" ap="+a.getActionPoints()+" fat="+a.getFatigue()+" guestThink=0");
            return self.facts();
        }.bindenv(this);
        return entry?
            m.MoveKit.start(f[3],a,from,to,m.Tactical,m.Gate,m.Time,@() self.turnState(),done,reaction):
            m.MoveKit.start(f[3],a,from,to,m.Tactical,m.Gate,m.Time,@() self.turnState(),done);
    },

    function ammoState(id)
    {
        local m=this.m;
        if(id=="actives.sling_stone"&&m.NomadSling!=null)
        {
            local q=m.NomadSling.capture(m.Ctx.Enemy,m.Gate.ItemSlot);
            if(q==null||q.Id!="weapon.nomad_sling")throw "BB_ARSENAL_NOMAD_SLING_STOCK";
            return {Kind=q.Box==null?"sling_empty":"sling_reserve",Ref=q.Box,Weapon=q.Main,
                Count=q.Reserve==null?0:q.Reserve,Skill=id,SkillObject=q.Skill,Debit=0,Sling=q};
        }
        if(m.Ranged==null||m.Ranged.pool(id)==null)return null;
        local state=m.Ranged.stock(m.Ctx.Enemy,id,m.Gate.ItemSlot);
        if(state==null)throw "BB_ARSENAL_NPC_PROJECTILE_NO_NATIVE_AMMO skill="+id+" reason="+m.Ranged.m.Reason;
        return state;
    },

    function checkAmmo(before,after)
    {
        if(before==null&&after==null)return "";
        if(before==null||after==null)throw "BB_ARSENAL_NPC_PROJECTILE_STOCK_DISAPPEARED";
        local s="Sling" in before;
        if(s!=("Sling" in after))throw "BB_ARSENAL_NOMAD_SLING_CHANGED_POOL";
        local r=s?this.m.NomadSling.pair(before.Sling,after.Sling):this.m.Ranged.receipt(before,after);
        if(r==null)throw "BB_ARSENAL_NPC_PROJECTILE_AMMO_NOT_CONFIRMED";
        return r;
    },

    function pairAmmo(t,s){return this.pairState(t)+(s==null?"":":"+s.Kind+":"+s.Count);},

    // Do not settle a projectile at launch. The engine can apply damage one
    // virtual-time callback later, and that callback has its own gameplay RNG.
    function projectileLaunch(root,row,skill,invoke,tape,ammo)
    {
        if(ammo==null)return this.daggerCall(root,row,skill,invoke,tape);
        local m=this.m,self=this;
        if(m.Impact!=null)throw "BB_ARSENAL_PROJECTILE_OVERLAPPING_NATIVE_IMPACT";
        local old=skill.onScheduledTargetHit, oldShield=skill.onShieldHit;
        local state={Skill=skill,Row=row,Original=old,Inline=false,Arming=true,Info=null};
        m.Impact=state;
        skill.onScheduledTargetHit=function(info){
            if(state.Arming)
            {
                if(state.Inline)throw "BB_ARSENAL_PROJECTILE_DUPLICATE_INLINE_IMPACT";
                state.Inline=true;
                return old.call(skill,info);
            }
            return self.observeProjectileImpact(root,state,info);
        };
        // This bounded lane uses a tested unshielded target. A shield callback
        // is not a target hit and must not be acknowledged by this adapter.
        skill.onShieldHit=function(info){throw "BB_ARSENAL_PROJECTILE_UNMAPPED_SHIELD_CALLBACK";};
        local value=null;
        try {value=this.daggerCall(root,row,skill,invoke,tape);}
        catch(e){skill.onScheduledTargetHit=old;skill.onShieldHit=oldShield;m.Impact=null;throw e;}
        skill.onScheduledTargetHit=old;skill.onShieldHit=oldShield;
        state.Arming=false;
        if(value.Result!=true||state.Inline)m.Impact=null;
        return value;
    },

    function nativeImpact(root,state,tape=null)
    {
        local m=this.m,info=state.Info;
        if(info==null||info.Skill!=state.Skill||info.User.getID()!=m.Ctx.Enemy.getID()||
           info.TargetEntity.getID()!=state.Row.Actor.getID()||m.Ctx.Gate.m.LastEpoch!=m.Ctx.Epoch||
           !state.Row.Actor.isAlive())throw "BB_ARSENAL_PROJECTILE_IMPACT_NOT_OWNED";
        return m.Calculator.run(root.Math,@() state.Original.call(state.Skill,info),tape,null,true);
    },

    function observeProjectileImpact(root,state,info)
    {
        local m=this.m;
        if(m.Impact!=state||state.Info!=null)throw "BB_ARSENAL_PROJECTILE_DUPLICATE_IMPACT";
        state.Info=info;
        if(m.Ctx.Role=="party_B")return;
        if(m.Last!=this.turnState())throw "BB_ARSENAL_PROJECTILE_IMPACT_HOST_BASELINE";
        local id=state.Skill.getID(), oldAmmo=this.ammoState(id), before=this.pairAmmo(state.Row.Actor,oldAmmo);
        local impact=this.nativeImpact(root,state);
        local newAmmo=this.ammoState(id),after=this.pairAmmo(state.Row.Actor,newAmmo);
        if(newAmmo.Ref!=oldAmmo.Ref||newAmmo.Count!=oldAmmo.Count)
            throw "BB_ARSENAL_PROJECTILE_IMPACT_AMMO_CHANGED";
        local wire=m.Calculator.envelope(id,state.Row.Company,state.Row.Slot,before,after,impact.Tape,true);
        if(wire==null)throw "BB_ARSENAL_PROJECTILE_UNREPRESENTED_IMPACT";
        if("WindupLease" in state&&!state.WindupLease.acknowledgeImpact(m.Ctx,m.Ctx.Enemy,state.Row.Actor,state.Skill))
            throw "BB_ARSENAL_AIMED_WINDUP_HOST_IMPACT_SCOPE";
        m.Last=this.turnState();m.Impact=null;++m.Count;++m.ImpactCount;
        m.Queue.push({Kind="impact",Wire=wire,Facts=this.facts()});
        this.logInfo("BB_COOP_HOST_AI_PROJECTILE_IMPACT role=party_A epoch="+m.Ctx.Epoch+
            " skill="+id+" witness="+after);
    },

    function replayProjectileImpact(root,d)
    {
        local m=this.m,s=m.Impact;
        if(s==null||s.Skill.getID()!=d.Skill||s.Row.Company!=d.Owner||s.Row.Slot!=d.Slot||!d.Result)
            throw "BB_ARSENAL_PROJECTILE_IMPACT_GUEST_IDENTITY";
        if(s.Info==null)return null;
        local before=this.ammoState(d.Skill);
        if(this.pairAmmo(s.Row.Actor,before)!=d.Before)throw "BB_ARSENAL_PROJECTILE_IMPACT_GUEST_BASELINE";
        this.nativeImpact(root,s,d.Tape);
        local after=this.ammoState(d.Skill),witness=this.pairAmmo(s.Row.Actor,after);
        if(before.Ref!=after.Ref||before.Count!=after.Count||witness!=d.After)
            throw "BB_ARSENAL_PROJECTILE_IMPACT_GUEST_RESULT";
        if("WindupLease" in s&&!s.WindupLease.acknowledgeImpact(m.Ctx,m.Ctx.Enemy,s.Row.Actor,s.Skill))
            throw "BB_ARSENAL_AIMED_WINDUP_GUEST_IMPACT_SCOPE";
        m.Impact=null;++m.Count;++m.ImpactCount;
        this.logInfo("BB_COOP_HOST_AI_PROJECTILE_IMPACT role=party_B epoch="+m.Ctx.Epoch+
            " skill="+d.Skill+" witness="+witness);
        return this.facts();
    },

    function nativeEnemyRing(root,row,skill,invoke,tape)
    {
        local m=this.m,c=m.Ctx,rows=[];
        foreach(r in c.Rows)rows.push({Actor=r.Actor,Side=r.Company,Slot=r.Slot});
        local area=m.EnemyRing.arm(c.Enemy,row.Actor.getTile(),skill,m.Gate,rows);
        if(area==null)throw "BB_ARSENAL_ENEMY_RING_NOT_BOUNDED";
        local x=m.Calculator.run(root.Math,@() m.EnemyRing.run(area,invoke),tape,null,true);
        if(x.Result==null||typeof x.Result.Value!="bool")throw "BB_ARSENAL_ENEMY_RING_NO_STOCK_RECEIPT";
        local facts=[];
        foreach(h in x.Result.Hits)
        {
            facts.push(h.Side+":"+h.Slot+":"+(h.Hit?1:0)+":"+h.Before.HP+":"+h.Before.Head.tointeger()+":"+
                h.Before.Body.tointeger()+":"+h.After.HP+":"+h.After.Head.tointeger()+":"+h.After.Body.tointeger());
        }
        local proof="";
        foreach(r in facts)proof+=(proof.len()==0?"":"|")+r;
        local ordered="";
        foreach(row in facts)ordered+=(ordered.len()==0?"":"_")+row;
        m.LastNativeRing={Targets=facts.len(),Proof=proof,Exact=ordered};
        this.logInfo("BB_COOP_HOST_AI_NATIVE_AREA role="+c.Role+" epoch="+c.Epoch+" skill="+skill.getID()+
            " targets="+facts.len()+" witness="+proof);
        return {Result=x.Result.Value,Tape=x.Tape};
    },

    function launchOrWait(root,row,skill,invoke,tape,ammo)
    {
        local m=this.m,c=m.Ctx;
        local id=skill.getID();
        if((id=="actives.round_swing"||id=="actives.split_axe")&&m.EnemyRing!=null)return this.nativeEnemyRing(root,row,skill,invoke,tape);
        if(!m.WindupEnabled||(id!="actives.aimed_shot"&&!(id=="actives.sling_stone"&&m.NomadSling!=null))||
            (c.Enemy.isHiddenToPlayer()&&!row.Actor.getTile().IsVisibleForPlayer))
            return this.projectileLaunch(root,row,skill,invoke,tape,ammo);
        if(ammo==null||m.Windup!=null||m.Impact!=null)throw "BB_ARSENAL_AIMED_WINDUP_OVERLAP";
        local lease=this.new("scripts/coop_arsenal_projectile_windup_lease_qa"),self=this,old=skill.onPerformAttack;
        if(!lease.arm(c,c.Epoch,c.Enemy,row.Actor,skill))throw "BB_ARSENAL_AIMED_WINDUP_SCOPE";
        local w={Lease=lease,Row=row,Skill=skill,Original=old};
        m.Windup=w;
        skill.onPerformAttack=function(tag){return self.observeWindup(root,w,tag);};
        local out=null;
        try{out=this.daggerCall(root,row,skill,invoke,tape);}
        catch(e){skill.onPerformAttack=old;m.Windup=null;throw e;}
        skill.onPerformAttack=old;
        if(out.Result!=true)throw "BB_ARSENAL_AIMED_WINDUP_NOT_SCHEDULED";
        return out;
    },

    function windupOnce(root,w,tape,oldStamp=null)
    {
        local m=this.m,c=m.Ctx,task=w.Lease.take(c);
        if(task==null)return null;
        local opening=this.ammoState(w.Skill.getID()), before=this.pairAmmo(w.Row.Actor,opening);
        if(oldStamp!=null&&before!=oldStamp)throw "BB_ARSENAL_AIMED_WINDUP_GUEST_BASELINE";
        local result=this.projectileLaunch(root,w.Row,w.Skill,@() w.Original.call(w.Skill,task.Tag),tape,opening);
        local closing=this.ammoState(w.Skill.getID());
        if(opening==null||closing==null||opening.Ref!=closing.Ref||closing.Count!=opening.Count)
            throw "BB_ARSENAL_AIMED_WINDUP_WRONG_AMMO";
        local pending=m.Impact!=null;
        if(!w.Lease.finish(c,pending))throw "BB_ARSENAL_AIMED_WINDUP_BAD_FINISH";
        if(pending)m.Impact.WindupLease<-w.Lease;
        m.Windup=null;++m.Count;++m.WindupCount;
        return {Before=before,After=this.pairAmmo(w.Row.Actor,closing),Result=result};
    },

    function observeWindup(root,w,tag)
    {
        local m=this.m,c=m.Ctx;
        if(m.Windup!=w)throw "BB_ARSENAL_AIMED_WINDUP_STALE_CALLBACK";
        if(!w.Lease.receiveNative(c,tag))throw "BB_ARSENAL_AIMED_WINDUP_WRONG_CALLBACK "+w.Lease.m.Reason;
        if(c.Role=="party_B")return true;
        if(m.Last!=this.turnState()||!w.Lease.authorize(c,{Actor=c.Enemy,Target=w.Row.Actor,Skill=w.Skill}))
            throw "BB_ARSENAL_AIMED_WINDUP_HOST_BASELINE";
        local v=this.windupOnce(root,w,null);
        if(v==null)throw "BB_ARSENAL_AIMED_WINDUP_HOST_CALLBACK";
        local wire=m.Calculator.envelope(w.Skill.getID(),w.Row.Company,w.Row.Slot,v.Before,v.After,v.Result.Tape,v.Result.Result);
        if(wire==null)throw "BB_ARSENAL_AIMED_WINDUP_UNREPRESENTED";
        m.Last=this.turnState();
        m.Queue.push({Kind="windup",Wire=wire,Facts=this.facts()});
        this.logInfo((w.Skill.getID()=="actives.sling_stone"?"BB_COOP_HOST_AI_NOMAD_SLING_WINDUP":"BB_COOP_HOST_AI_AIMED_WINDUP")+
            " role=party_A epoch="+c.Epoch+" shots="+m.WindupCount);
        return v.Result.Result;
    },

    function pollWindup(root,w,d)
    {
        local v=this.windupOnce(root,w,d.Tape,d.Before);
        if(v==null)return null;
        if(v.After!=d.After||v.Result.Result!=d.Result)throw "BB_ARSENAL_AIMED_WINDUP_GUEST_MISMATCH";
        this.logInfo((w.Skill.getID()=="actives.sling_stone"?"BB_COOP_HOST_AI_NOMAD_SLING_WINDUP":"BB_COOP_HOST_AI_AIMED_WINDUP")+
            " role=party_B epoch="+this.m.Ctx.Epoch+" shots="+this.m.WindupCount);
        return this.facts();
    },

    function startEnemyShatter(root,row,tile,skill,invoke,tape,expected=null)
    {
        local m=this.m,c=m.Ctx,rows=[];
        if(m.EnemyShatter==null||m.PendingShatter!=null||m.Tactical==null)
            throw "BB_ARSENAL_ENEMY_SHATTER_SCOPE";
        foreach(r in c.Rows)rows.push({Actor=r.Actor,Side=r.Company,Slot=r.Slot});
        local area=m.EnemyShatter.prepare(c.Enemy,tile,skill,m.Gate,rows);
        if(area==null)throw "BB_ARSENAL_ENEMY_SHATTER_NOT_BOUNDED";
        local before=this.pairState(row.Actor),
            native=m.Calculator.run(root.Math,@() m.EnemyShatter.callStock(area,invoke),tape,null,true);
        if(native.Result==null||typeof native.Result.Value!="bool")
            throw "BB_ARSENAL_ENEMY_SHATTER_NO_NATIVE_RECEIPT";
        m.PendingShatter={Native=native,Before=before,Row=row,Area=area,Expected=expected,T0=m.Time.getRealTimeF()};
        return native.Result.Value;
    },

    function checkEnemyShatter()
    {
        local m=this.m,c=m.Ctx,s=m.PendingShatter;
        if(s==null)return null;
        local effect=m.EnemyShatter.finish(s.Area,m.Tactical.getNavigator());
        if(effect==null)throw "BB_ARSENAL_ENEMY_SHATTER_NATIVE_EFFECT";
        if(effect.Pending)
        {
            if(m.Time.getRealTimeF()-s.T0>8.0)throw "BB_ARSENAL_ENEMY_SHATTER_NATIVE_MOVE_TIMEOUT";
            return null;
        }
        local proof="",receipt="";
        foreach(r in effect.Rows)
        {
            local q=r.Side+":"+r.Slot+":"+r.BeforeHP+":"+r.AfterHP+":"+r.Proof;
            proof+=(proof==""?"":"|")+q;
            // Keep the normal battle-state checks, and compare the two exact
            // outcome records including navigation before releasing the turn.
            local safe="";
            for(local i=0;i<q.len();++i)safe+=q[i]==62?"-":q.slice(i,i+1);
            receipt+=(receipt==""?"":"_")+safe;
        }
        local after=this.pairState(s.Row.Actor),tag=after+"__shatter__"+receipt,
            facts=this.facts(),verdict=s.Native.Result.Value;
        if(s.Expected==null)
        {
            local wire=m.Calculator.envelope("actives.shatter",s.Row.Company,s.Row.Slot,s.Before,tag,s.Native.Tape,verdict);
            if(wire==null||after==s.Before)throw "BB_ARSENAL_ENEMY_SHATTER_INVALID_NATIVE_RESULT";
            m.Queue.push({Kind="skill",Wire=wire,Facts=facts});
            m.Last=this.turnState();
        }
        else if(s.Expected.Result!=verdict||s.Expected.After!=tag)
            throw "BB_ARSENAL_ENEMY_SHATTER_OUTCOME_MISMATCH";
        m.PendingShatter=null;
        m.LastNativeShatter={Targets=effect.Rows.len(),Proof=proof};
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_NATIVE_SHATTER role="+c.Role+" epoch="+c.Epoch+" targets="+effect.Rows.len()+" witness="+proof);
        return facts;
    },

    function startEnemyCascade(root,row,tile,skill,invoke,expected=null)
    {
        local m=this.m,c=m.Ctx;
        if(m.EnemyCascade==null||m.PendingCascade!=null||m.Tactical==null||m.Time==null)
            throw "BB_ARSENAL_NAMED_CASCADE_CONTEXT";
        local book=m.EnemyCascade.opening(m.Calculator,root.Math,expected==null?null:expected.CascadeTape),
            w=this.new("scripts/coop_arsenal_cascade_witness_qa"), before=this.pairState(row.Actor),
            control=m.EnemyCascade;
        if(book==null)throw "BB_ARSENAL_NAMED_CASCADE_INPUT";
        local area=w.arm(c.Enemy,row.Actor,tile,skill,m.Gate,m.Time,@(i,fn) control.strike(book,i,fn));
        if(area==null)throw "BB_ARSENAL_NAMED_CASCADE_PRESTATE";
        local begin=function(){
            if(!w.play(area,invoke))throw "BB_ARSENAL_NAMED_CASCADE_FIRST_STOCK_ACTION";
            return area.Hits[0].Hit;
        };
        local launch=control.launch(book,begin);
        if(launch==null)throw "BB_ARSENAL_NAMED_CASCADE_NO_LAUNCH";
        m.PendingCascade={Area=area,Book=book,Before=before,Row=row,Expected=expected,T0=m.Time.getRealTimeF(),First=launch.First};
        return launch.First;
    },

    function checkEnemyCascade()
    {
        local m=this.m,c=m.Ctx,s=m.PendingCascade;
        if(s==null)return null;
        if(m.Time.getRealTimeF()-s.T0>8.0)throw "BB_ARSENAL_NAMED_CASCADE_TIMEOUT";
        if(s.Area.Hits.len()<3||s.Area.Actor.getSkills().isBusy())return null;
        local w=this.new("scripts/coop_arsenal_cascade_witness_qa"), ordered=w.finish(s.Area),
            done=m.EnemyCascade.complete(s.Book,ordered);
        if(done==null)throw "BB_ARSENAL_NAMED_CASCADE_NATIVE_RESULT";
        local result="",safe="";
        foreach(r in done.Hits)
        {
            local exact=(r.Hit?1:0)+":"+r.Before.HP+":"+r.After.HP+":"+r.Before.Head.tointeger()+":"+
                r.After.Head.tointeger()+":"+r.Before.Body.tointeger()+":"+r.After.Body.tointeger();
            result+=(result==""?"":"|")+exact;
            safe+=(safe==""?"":"_")+exact;
        }
        local after=this.pairState(s.Row.Actor),tag=after+"__cascade__"+safe,facts=this.facts();
        if(s.Expected==null)
        {
            local wire=m.Calculator.envelope("actives.cascade",s.Row.Company,s.Row.Slot,s.Before,tag,done.Tape,s.First);
            if(wire==null||after==s.Before)throw "BB_ARSENAL_NAMED_CASCADE_INVALID_RESULT";
            m.Queue.push({Kind="skill",Wire=wire,Facts=facts});
            m.Last=this.turnState();
        }
        else if(s.Expected.Result!=s.First||s.Expected.After!=tag||s.Expected.CascadeTape!=done.Tape)
            throw "BB_ARSENAL_NAMED_CASCADE_OUTCOME_MISMATCH";
        m.PendingCascade=null;m.LastNativeCascade={Hits=done.Hits.len(),Proof=result};
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_NATIVE_CASCADE role="+c.Role+" epoch="+c.Epoch+" hits="+done.Hits.len()+" witness="+result);
        return facts;
    },

    function startEnemyPassive(root,row,skill,invoke,expected=null)
    {
        local m=this.m,c=m.Ctx,p=m.EnemyPassive;
        if(p==null||m.PendingPassive!=null||m.Tactical==null||m.Time==null||
            p.Skill!=skill.getID()||row.Company!=p.Company||row.Slot!=p.TargetSlot||row.Actor==null)
            throw "BB_ARSENAL_ENEMY_PASSIVE_SCOPE";
        local before=this.pairState(row.Actor),codec=this.new("scripts/coop_arsenal_enemy_perk_rng_qa"),
            book=codec.opening(m.Calculator,root.Math,expected==null?null:expected.PassiveTape);
        if(book==null)throw "BB_ARSENAL_ENEMY_PASSIVE_TAPE";
        local wrap=@(fn) codec.impact(book,fn),area=null,w=null,launch=null,
            shield=p.Perk=="perk.shield_bash",flow=p.Perk=="perk.battle_flow";
        if(flow)
        {
            if(p.Company!="party_A"||p.TargetSlot!=56||m.PassiveCasualty!=null)
                throw "BB_ARSENAL_BATTLE_FLOW_TEST_TARGET_NOT_BOUND";
            local old=row.Actor.getTile().SquareCoords;
            m.PassiveCasualty={Row=row,Actor=row.Actor,Id=row.Actor.getID(),X=old.X,Y=old.Y,Slot=row.Slot,Confirmed=false};
        }
        if(shield)
        {
            w=this.new("scripts/coop_arsenal_shield_bash_passive_qa");
            area=w.opening(c.Enemy,row.Actor,skill,m.Gate);
            if(area==null)throw "BB_ARSENAL_ENEMY_SHIELD_BASH_NOT_BOUNDED";
            launch=codec.launch(book,function(){return w.launch(area,invoke,wrap)?area.Result:null;});
        }
        else if(flow)
        {
            w=this.new("scripts/coop_arsenal_battle_flow_native_call_qa");
            area=w.opening(c.Enemy,row.Actor,skill,wrap);
            if(area==null||!w.arm(area))throw "BB_ARSENAL_BATTLE_FLOW_TEST_ACTION_NOT_BOUNDED";
            launch=codec.launch(book,invoke);
        }
        else
        {
            w=this.new("scripts/coop_arsenal_damage_passive_witness_qa");
            area=w.arm(c.Enemy,row.Actor,skill,p.Perk,m.Gate,wrap);
            if(area==null)throw "BB_ARSENAL_ENEMY_DAMAGE_PERK_NOT_BOUNDED";
            launch=codec.launch(book,invoke);
        }
        if(launch==null||!launch.First)
        {
            local dice="none";
            if(book.Launch!=null){foreach(draw in book.Launch){if(draw.len()==3&&draw[0]==1&&draw[1]==100){dice=draw[2].tostring();break;}}}
            local diag=shield&&area!=null&&"StockNonHitProbe" in area?area.StockNonHitProbe:null;
            this.logInfo("BB_COOP_ARSENAL_NATIVE_PASSIVE_NONHIT role="+c.Role+" skill="+p.Skill+
                " perk="+p.Perk+" first_d100="+dice+
                (diag==null?"":" stock_miss="+diag.Miss+" attack_odds="+diag.Odds+" native_dest="+diag.Destination+
                " immune="+diag.Immune+" rooted="+diag.Rooted+" fatigue="+area.Before.Fat+":"+diag.FatAfter));
            w.close(area);
            throw "BB_ARSENAL_ENEMY_PASSIVE_MISSED_STOCK_ATTACK";
        }
        m.PendingPassive={Area=area,Observer=w,Codec=codec,Book=book,Shield=shield,Flow=flow,Before=before,
            Row=row,Expected=expected,T0=m.Time.getRealTimeF(),First=launch.First};
        return launch.First;
    },

    function confirmPassiveCasualty(row)
    {
        local f=this.m.PassiveCasualty;
        if(f==null||f.Confirmed||row==null||row.Actor==null||row.Actor!=f.Actor||
            row.Company!="party_A"||row.Slot!=56||row.Slot!=f.Slot||row.Actor.isAlive())
            return null;
        f.Confirmed=true;
        return f;
    }

    function checkEnemyPassive()
    {
        local m=this.m,c=m.Ctx,s=m.PendingPassive,p=m.EnemyPassive;
        if(s==null)return null;
        if(m.Time.getRealTimeF()-s.T0>8.0){s.Observer.close(s.Area);throw "BB_ARSENAL_ENEMY_PASSIVE_TIMEOUT";}
        if((s.Flow?s.Area.Proof==null:s.Area.Impact==null)||c.Enemy.getSkills().isBusy())return null;
        local done=s.Observer.finish(s.Area),tape=s.Codec.finish(s.Book),receipt=null;
        if(done==null||tape==null||(!s.Shield&&s.Book.Mode!="i"))throw "BB_ARSENAL_ENEMY_PASSIVE_NO_NATIVE_DIRECT_HIT";
        if(s.Flow)
        {
            // Observer.finish has already verified the real native kill and refund.
            local fallen=this.confirmPassiveCasualty(s.Row);
            if(fallen==null)throw "BB_ARSENAL_BATTLE_FLOW_FALL_NOT_WITNESSED";
            this.logInfo("BB_COOP_ARSENAL_W25_CASUALTY_ID role="+c.Role+" before="+fallen.Id+" after="+s.Row.Actor.getID());
            receipt="flow:"+fallen.X+":"+fallen.Y+":"+fallen.Slot+":"+done;
        }
        else if(s.Shield)
        {
            local before=s.Area.Before,v=s.Row.Actor,xy=v.getTile().SquareCoords;
            receipt="shield:"+before.X+":"+before.Y+":"+xy.X+":"+xy.Y+":"+before.HP+":"+v.getHitpoints()+
                ":"+before.Body+":"+v.getArmor(m.Gate.BodyPart.Body).tointeger()+":"+done.Roll;
        }
        else
        {
            local d=done.Delta,hit=done.HitProps,imp=done.Impact,a=imp.Before,b=imp.After,
                milli=@(v) (v*1000.0+0.5).tointeger();
            receipt=(p.Perk=="perk.devastating_strikes"?"devastating":"sundering")+":"+milli(d.Before)+":"+
                milli(d.After)+":"+milli(hit.Total)+":"+milli(hit.Armor)+":"+a.HP+":"+b.HP+":"+
                a.Head+":"+b.Head+":"+a.Body+":"+b.Body+":"+milli(imp.RawHP)+":"+milli(imp.RawArmor);
        }
        local after=this.pairState(s.Row.Actor,s.Row),tag=after+"__perk__"+receipt,facts=this.facts();
        if(s.Expected==null)
        {
            local wire=m.Calculator.envelope(p.Skill,s.Row.Company,s.Row.Slot,s.Before,tag,tape,s.First);
            if(wire==null||after==s.Before)throw "BB_ARSENAL_ENEMY_PASSIVE_INVALID_RESULT";
            m.Queue.push({Kind="skill",Wire=wire,Facts=facts});
            m.Last=this.turnState();
        }
        else if(s.Expected.Result!=s.First||s.Expected.After!=tag||s.Expected.PassiveTape!=tape)
            throw "BB_ARSENAL_ENEMY_PASSIVE_OUTCOME_MISMATCH";
        m.PendingPassive=null;m.LastNativePassive={Perk=p.Perk,Proof=receipt};
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_NATIVE_PERK role="+c.Role+" epoch="+c.Epoch+" perk="+p.Perk+" witness="+receipt);
        return facts;
    },

    function prepareSynchronousFall(row,ammo)
    {
        if(this.m.NativeCasualties==null||ammo!=null)return null;
        if(row==null||row.Actor==null||!row.Actor.isAlive()||!row.Actor.isPlacedOnMap())
            throw "scoped-ai-unknown-live-target";
        local z=row.Actor.getTile().SquareCoords,k=row.Company+":"+row.Slot;
        if(k in this.m.NativeCasualties)throw "scoped-ai-old-casualty-slot";
        return { Key=k, Row=row, Actor=row.Actor, Slot=row.Slot, X=z.X,Y=z.Y,Confirmed=false };
    },

    function checkSynchronousFall(fall,hit)
    {
        if(fall==null)return;
        if(fall.Actor.isAlive()){
            if(!fall.Actor.isPlacedOnMap())throw "scoped-ai-target-left-tactical-map";
            return;
        }
        local falls=this.m.NativeCasualties;
        if(falls==null||hit!=true||fall.Confirmed||fall.Key in falls||fall.Row.Actor!=fall.Actor)
            throw "scoped-ai-unverified-native-fall";
        fall.Confirmed=true;
        falls[fall.Key]<-fall;
    },

    function capture(root,skill,old,tile,free)
    {
        local m=this.m, t=this.at(tile);
        if(m.Move!=null&&!this.checkMove())throw "scoped-ai-attack-before-native-movement";
        if(t==null || free || m.Last!=this.turnState() ||
          m.Queue.len()>=8 || !t.Actor.isAlive() || !skill.isUsable() || !skill.isAffordable())
            throw "dagger-pilot-unmapped-host-action";
        if(m.EnemyPassive!=null&&skill.getID()==m.EnemyPassive.Skill)
            return this.startEnemyPassive(root,t,skill,@() old.call(skill,tile,free));
        if(skill.getID()=="actives.cascade"&&m.EnemyCascade!=null)
            return this.startEnemyCascade(root,t,tile,skill,@() old.call(skill,tile,free));
        if(skill.getID()=="actives.shatter"&&m.EnemyShatter!=null)
            return this.startEnemyShatter(root,t,tile,skill,@() old.call(skill,tile,free),null);
        local opening=this.ammoState(skill.getID()), before=this.pairAmmo(t.Actor,opening);
        if(opening!=null&&!("Sling" in opening)&&opening.Count<2)throw "BB_ARSENAL_NPC_PROJECTILE_LAST_AMMO_OUTSIDE_SCOPE";
        local fall=this.prepareSynchronousFall(t,opening);
        local result=this.launchOrWait(root,t,skill,@() old.call(skill,tile,free),null,opening);
        this.checkSynchronousFall(fall,result.Result);
        local closing=this.ammoState(skill.getID()), ammunition=this.checkAmmo(opening,closing);
        local after=this.pairAmmo(t.Actor,closing), facts=this.facts();
        if(ammunition!="")
        {
            this.logInfo("BB_COOP_HOST_AI_PROJECTILE_AMMO role=party_A epoch="+m.Ctx.Epoch+" proof="+ammunition);
            this.logInfo("BB_COOP_HOST_AI_PROJECTILE_WORLD_STAMP role=party_A epoch="+m.Ctx.Epoch+
                " stamp="+facts.Stamp+" state="+this.turnState());
        }
        local receipt=after;
        if((skill.getID()=="actives.round_swing"||skill.getID()=="actives.split_axe")&&m.EnemyRing!=null)
        {
            if(m.LastNativeRing==null||m.LastNativeRing.Targets!=2)throw "BB_ARSENAL_ENEMY_RING_NOT_PAIRED";
            receipt+="__ring__"+m.LastNativeRing.Exact;
        }
        local wire=m.Calculator.envelope(skill.getID(),t.Company,t.Slot,before,receipt,result.Tape,result.Result);
        if(wire==null || before==after)throw "dagger-pilot-invalid-native-result";
        m.Last=this.turnState();
        m.Queue.push({Kind="skill",Wire=wire,Facts=facts});
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_CAPTURE epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+skill.getID()+" hit="+result.Result+" before="+before+" after="+after);
        return result.Result;
    },

    function journalWaitEnabled()
    {
        local c=this.m.Ctx;
        return c!=null&&"HostActionJournalV1" in c&&c.HostActionJournalV1==true;
    },

    function nativeWaitReady(bar,actor)
    {
        return this.journalWaitEnabled()&&bar!=null&&actor!=null&&actor.isAlive()&&
               !actor.isPlayerControlled()&&actor.getID()==this.m.Ctx.Enemy.getID()&&
               bar.coopAiWaitReady(actor);
    },

    function captureNativeWait(bar,actor)
    {
        local m=this.m;
        if(!this.journalWaitEnabled()||m.Ctx.Role!="party_A"||actor==null||
           actor.getID()!=m.Ctx.Enemy.getID()||m.WaitRequested)throw "scoped-ai-foreign-native-wait";
        if(!this.nativeWaitReady(bar,actor))return false;
        if(m.Move!=null||m.Counter!=null||m.Impact!=null||m.Windup!=null)
            throw "scoped-ai-wait-with-unfinished-action";
        // Stock asked to wait. Give the AI the native Boolean result, but
        // postpone the queue mutation until the guest receives this decision.
        m.WaitRequested=true;
        this.logInfo("BB_COOP_HOST_AI_NATIVE_WAIT_CAPTURE epoch="+m.Ctx.Epoch+" slot="+m.Ctx.EnemySlot);
        return true;
    },

    function runHost(root,runAI)
    {
        local a=this.m.Ctx.Enemy, rows=[], me=this, m=this.m;
        if(m.Move!=null){
            if(this.checkMove())return;
            if("Entry" in m.Move&&m.Move.Entry!=null&&m.Move.Entry.Result==true)return;
        }
        // Install on the exact native instances for one synchronous engine tick.
        // No base game files are patched and no behaviour scores are changed.
        try
        {
            foreach(id in this.m.Skills)
            {
                local skill=a.getSkills().getSkillByID(id), old=skill.use;
                rows.push({Skill=skill,Original=old});
                skill.use=function(tile,free=false){return me.capture(root,skill,old,tile,free);};
            }
            runAI();
        }
        catch(e){
            foreach(x in rows)x.Skill.use=x.Original;
            throw e;
        }
        foreach(x in rows)x.Skill.use=x.Original;
        if(m.MotionFault!=null)throw m.MotionFault;
        if(m.PendingShatter!=null||m.PendingCascade!=null||m.PendingPassive!=null)return;
        if(m.Move!=null&&!this.checkMove())return;
        local now=this.turnState();
        if(this.m.Last!=now)
        {
            local before=this.m.Calculator.split(this.m.Last,"|"), after=this.m.Calculator.split(now,"|"), count=0;
            for(local i=0;i<before.len() && i<after.len();++i)
                if(before[i]!=after[i] && ++count<=6)
                    this.logWarning("BB_COOP_HOST_AI_DAGGER_UNRECORDED epoch="+this.m.Ctx.Epoch+
                        " row="+i+" finished="+a.getAIAgent().isFinished()+" from="+before[i]+" to="+after[i]);

            if(m.Tactical!=null)
            {
                local behavior=a.getAIAgent().m.ActiveBehavior;
                this.logWarning("BB_COOP_HOST_AI_MOTION_DIAG travelling="+m.Tactical.getNavigator().isTravelling(a)+
                    " active="+(behavior==null?"none":behavior.getID().tostring())+
                    " nativeHook="+("CoopScopedHostAiMotionQA" in root));
            }
            throw "dagger-pilot-host-unrecorded-change";
        }
    },

    function project(root,k,p)
    {
        local m=this.m;
        if(k=="finish")
        {
            local waiting=this.journalWaitEnabled()&&p=="wait:"+m.Count;
            if((!waiting&&p!="done:"+m.Count)||m.Counter!=null||m.Impact!=null||m.Windup!=null||
                m.PendingShatter!=null||m.PendingCascade!=null||m.PendingPassive!=null)return null;
            m.WaitRequested=waiting;
            m.FinishFacts=this.facts();
            return m.FinishFacts;
        }
        if(k=="move")return this.projectMove(p,root);
        if(k!="skill" && k!="riposte" && k!="impact" && k!="windup")return null;
        local d=m.Calculator.decode(p,k=="riposte");
        if(d==null)return null;
        if(k=="windup")
        {
            local w=m.Windup,self=this;
            if(!m.WindupEnabled||w==null||w.Skill.getID()!=d.Skill||w.Row.Company!=d.Owner||w.Row.Slot!=d.Slot||
                !w.Lease.authorize(m.Ctx,{Actor=m.Ctx.Enemy,Target=w.Row.Actor,Skill=w.Skill}))
                throw "BB_ARSENAL_AIMED_WINDUP_GUEST_SCOPE";
            return {Poll=@() self.pollWindup(root,w,d)};
        }
        if(k=="impact")
        {
            if(m.Ranged==null)throw "BB_ARSENAL_PROJECTILE_IMPACT_OUTSIDE_SCOPE";
            local self=this;
            return {Poll=@() self.replayProjectileImpact(root,d)};
        }
        if(k=="riposte")
        {
            local self=this;
            if(m.Counter==null)throw "dagger-pilot-guest-counter-not-scheduled";
            return {Poll=@() self.applyCounter(root,d)};
        }
        local a=m.Ctx.Enemy, target=null;
        foreach(r in m.Ctx.Rows)
            if(r.Company==d.Owner && r.Slot==d.Slot){if(target!=null)return null;target=r;}
        if(target==null || !target.Actor.isAlive())return null;
        local opening=this.ammoState(d.Skill);
        if(this.pairAmmo(target.Actor,opening)!=d.Before||(opening!=null&&!("Sling" in opening)&&opening.Count<2))return null;
        local sk=a.getSkills().getSkillByID(d.Skill);
        if(sk==null || !sk.isUsable() || !sk.isAffordable())return null;
        if(m.EnemyPassive!=null&&d.Skill==m.EnemyPassive.Skill)
        {
            local tile=target.Actor.getTile(),self=this;
            if(!("PassiveTape" in d))return null;
            this.startEnemyPassive(root,target,sk,@() sk.use(tile,false),d);
            return {Poll=@() self.checkEnemyPassive()};
        }
        if(d.Skill=="actives.cascade"&&m.EnemyCascade!=null)
        {
            local tile=target.Actor.getTile(),self=this;
            this.startEnemyCascade(root,target,tile,sk,@() sk.use(tile,false),d);
            return {Poll=@() self.checkEnemyCascade()};
        }
        if(d.Skill=="actives.shatter"&&m.EnemyShatter!=null)
        {
            local tile=target.Actor.getTile(),self=this;
            this.startEnemyShatter(root,target,tile,sk,@() sk.use(tile,false),d.Tape,d);
            return {Poll=@() self.checkEnemyShatter()};
        }
        local fall=this.prepareSynchronousFall(target,opening);
        local result=this.launchOrWait(root,target,sk,@() sk.use(target.Actor.getTile(),false),d.Tape,opening);
        this.checkSynchronousFall(fall,result.Result);
        local closing=this.ammoState(d.Skill), ammunition=this.checkAmmo(opening,closing);
        local receipt=this.pairAmmo(target.Actor,closing);
        if((d.Skill=="actives.round_swing"||d.Skill=="actives.split_axe")&&m.EnemyRing!=null)
        {
            if(m.LastNativeRing==null||m.LastNativeRing.Targets!=2)return null;
            receipt+="__ring__"+m.LastNativeRing.Exact;
        }
        if(result.Result!=d.Result || receipt!=d.After)return null;
        if(ammunition!="")
        {
            this.logInfo("BB_COOP_HOST_AI_PROJECTILE_AMMO role=party_B epoch="+m.Ctx.Epoch+" proof="+ammunition);
            this.logInfo("BB_COOP_HOST_AI_PROJECTILE_WORLD_STAMP role=party_B epoch="+m.Ctx.Epoch+
                " stamp="+this.facts().Stamp+" state="+this.turnState());
        }
        ++m.Count;
        this.logInfo("BB_COOP_HOST_AI_DAGGER_REPLAY epoch="+m.Ctx.Epoch+" step="+m.Count+
            " skill="+d.Skill+" hit="+d.Result+" before="+d.Before+" after="+d.After+" guestThink=0");
        return this.facts();
    },

    function tick(root,runAI,tactical=null,time=null)
    {
        local m=this.m, c=m.Ctx, chan=m.Chan;
        m.Tactical=tactical;
        m.Time=time;
        if(c.Role=="party_A"&&m.MoveKit!=null)
        {
            local hook=this.motionHook(c);
            local activeRecoil=m.Move!=null&&"Entry" in m.Move&&m.Move.Entry!=null&&m.Move.Entry.Result==true;
            if(activeRecoil){
                // The paid movement and native hit are already recorded.
                // Leave the involuntary return entirely to stock; observe
                // only its separate onMovementFinish completion event.
                if(hook in root&&root[hook]==this)delete root[hook];
            }else if(!(hook in root))root[hook]<-this;
            else if(root[hook]!=this)throw "scoped-ai-foreign-movement-capture";
        }
        if(chan.readyToRelease())
        {
            local finished=chan.pollRelease(root);
            local hook=this.motionHook(c);
            if(finished&&hook in root&&root[hook]==this)delete root[hook];
            return finished;
        }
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
        if(m.PendingShatter!=null){this.checkEnemyShatter();return false;}
        if(m.PendingCascade!=null){this.checkEnemyCascade();return false;}
        if(m.PendingPassive!=null){this.checkEnemyPassive();return false;}
        if(!m.End && m.Counter==null && m.Impact==null && m.Windup==null)
        {
            if(m.Ranged==null||m.Count==0||!c.Enemy.getAIAgent().isFinished())this.runHost(root,runAI);
            if((m.WaitRequested||c.Enemy.getAIAgent().isFinished()) && m.Counter==null && m.Move==null && m.Impact==null && m.Windup==null && m.PendingShatter==null && m.PendingCascade==null && m.PendingPassive==null)
            {
                m.End=true;
                m.FinishFacts=this.facts();
                m.Queue.push({Kind="finish",Wire=(m.WaitRequested?"wait:":"done:")+m.Count,Facts=m.FinishFacts});
            }
        }
        return false;
    }
};