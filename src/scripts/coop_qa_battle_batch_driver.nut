// QA-only native batch driver. Does not publish multiplayer inputs or write a campaign save.
this.coop_qa_battle_batch_driver <- {
    m={Rows=null,Multi=false,NextAction=0,SeenActions=0,SameTurnDagger=false,Showcase=false,RollVariant=1,Seen=null,Pending=null,Waiting=null,Players=0,Enemies=0,Stopped=false},

    function configure(friend,foe,variant,showcase,sameTurnDagger,multi=false)
    {
        if(this.m.Rows!=null || (variant!=1 && variant!=2) || friend.len()!=16 || foe.len()!=16) return false;
        local rows={}, foes={};
        foreach(r in friend) foes[r.Actor.getID()]<-true;
        foreach(r in foe) foes[r.Actor.getID()]<-true;
        if(foes.len()!=32) return false;
        foreach(set in [friend,foe]) foreach(r in set)
        {
            if(r.Actor==null || r.Target==null || r.Actor==r.Target || !(r.Target.getID() in foes)) return false;
            rows[r.Actor.getID()]<-r;
        }
        if(multi)
            foreach(set in [friend,foe]) foreach(r in set)
                if(!("Actions" in r.Probe) || r.Probe.Actions.len()<2 || r.Probe.Actions.len()>3) return false;
        this.m.Multi=multi;
        this.m.Rows=rows;this.m.RollVariant=variant;this.m.Showcase=showcase;this.m.SameTurnDagger=sameTurnDagger;this.m.Seen={};return true;
    },

    function vitals(a,c)
    {
        return a.getHitpoints()+","+a.getArmor(c.BodyPart.Head).tointeger()+","+
            a.getArmor(c.BodyPart.Body).tointeger()+","+(a.isAlive()?1:0);
    },

    function attempt(row,seed,c,now)
    {
        local a=row.Actor, action=this.m.Multi?row.Probe.Actions[this.m.NextAction]:null;
        local t=action!=null && action.Mode=="SELF"?a:row.Target;
        local skillId=action==null?row.Probe.Spec.Skill:action.Skill;
        local s=a.getSkills().getSkillByID(skillId);
        local p={ Row=row, At=now, Before=this.vitals(t,c), AP=a.getActionPoints(),
            Cost=0, Fatigue=a.getFatigue(), Verdict="REFUSED", Happens=false,
            Action=action, Target=t, SkillId=skillId };
        if(!a.isAlive() || !a.isPlacedOnMap() || !t.isAlive() || !t.isPlacedOnMap() || s==null ||
            !s.isUsable() || !s.isAffordable() || !s.isInRange(t.getTile()) ||
            !s.onVerifyTarget(a.getTile(),t.getTile())) return p;
        if(this.m.Multi && action.Mode=="TARGET" && s.isTargeted() && s.m.IsVisibleTileNeeded &&
            !t.getTile().IsVisibleForEntity)
        {
            // The scripted batch skips normal AI evaluation. Recompute the
            // actor's real stock vision; do not reveal or modify the target.
            a.updateVisibilityForFaction();
            p.VisionRefresh<-true;
            if(!t.getTile().IsVisibleForEntity){p.Verdict="BLOCKED_VISIBILITY";return p;}
        }
        p.Cost=s.getActionPointCost()+a.getCurrentProperties().AdditionalActionPointCost;
        if(p.Cost<0 || p.Cost>p.AP) return p;
        seed("BB-BATCH-"+this.m.RollVariant+":"+row.Probe.Id+(action==null?"":":"+this.m.NextAction));
        local result=s.use(t.getTile());
        p.Verdict=typeof result=="bool" ? (result?"HIT":"MISS") : "APPLIED";
        p.Happens=true;
        return p;
    },

    function tick(bar,gate,clock,c,seed,report)
    {
        if(this.m.Stopped || this.m.Rows==null) return;
        local a=bar.getActiveEntity(), now=clock.getRealTimeF();
        if(a==null) return;
        local id=a.getID();
        if(this.m.Waiting!=null)
        {
            local previous=this.m.Waiting;
            if(id==previous)
            {
                if(gate.m.AdvancePermitEpoch!=null) bar.initNextTurn();
                return;
            }
            this.m.Waiting=null;
            if(!gate.recordHostTurn(a,(gate.m.LastEpoch.tointeger()+1).tostring()))
                throw "BB_COOP_BATCH_QA_TURN_GATE";
        }
        if(!(id in this.m.Rows) || id in this.m.Seen) throw "BB_COOP_BATCH_QA_UNEXPECTED_TURN";
        local row=this.m.Rows[id], source=row.Probe.Owner;
        if((source=="enemy" && this.m.Players!=16) || (source!="enemy" && this.m.Enemies!=0))
            throw "BB_COOP_BATCH_QA_WRONG_PHASE";
        if(this.m.Pending==null)
        {
            this.m.Pending=this.attempt(row,seed,c,now);
            return;
        }
        local p=this.m.Pending;
        if(p.Row.Actor.getID()!=id) throw "BB_COOP_BATCH_QA_PENDING_TURN_CHANGED";
        if(now-p.At<(this.m.Showcase?1.40:0.24) || (a.getSkills().isBusy() && now-p.At<3.0)) return;
        local after=a.getActionPoints(), vitals=this.vitals(p.Target,c), verdict=p.Verdict;
        if(p.Happens && (a.getSkills().isBusy() || after!=p.AP-p.Cost)) verdict="UNVERIFIED";
        if(this.m.Multi && p.Action.Mode=="SELF" && p.Happens && verdict!="UNVERIFIED")
        {
            local ok=p.Action.Witness=="recover"?a.getFatigue()<p.Fatigue:
                a.getSkills().getSkillByID(p.Action.Witness)!=null;
            if("Bag" in p.Action) ok=ok && a.getItems().getItemAtBagSlot(0)==null;
            verdict=ok?"EFFECT":"NO_EFFECT";
        }
        else if(p.Happens && p.Verdict=="APPLIED" && p.Before==vitals) verdict="NO_DELTA";
        if(this.m.Multi)
        {
            report("BB_COOP_BATCH_MULTI_ACTION owner="+source+" slot="+row.Probe.Slot+
                " step="+(this.m.NextAction+1)+" skill="+p.SkillId+" verdict="+verdict+
                " ap="+p.AP+","+after+" cost="+p.Cost+" fatigue="+p.Fatigue+","+a.getFatigue()+
                " from="+p.Before+" to="+vitals+("VisionRefresh" in p?" stockVisionRefresh=1":""));
            ++this.m.SeenActions;
            ++this.m.NextAction;
            if(this.m.NextAction<row.Probe.Actions.len())
            {
                this.m.Pending=null;
                return;
            }
            this.m.NextAction=0;
        }
        else
        if("FirstReceipt" in p)
        {
            if(!p.Happens || p.ProbeWeapon!=a.getItems().getItemAtSlot(c.ItemSlot.Mainhand) ||
                p.AP!=5 || after!=1 || p.Cost!=4 || (verdict!="HIT" && verdict!="MISS"))
                throw "BB_COOP_BATCH_DAGGER_FOLLOWUP_REFUSED";
            report("BB_COOP_BATCH_SAME_TURN_DAGGER "+p.FirstReceipt+" second="+verdict+
                " ap=9,5,1 fatigue="+p.Fatigue+","+a.getFatigue()+" from="+p.Before+" to="+vitals);
        }
        else
        {
            report("BB_COOP_BATCH_NATIVE_ACTION owner="+source+" slot="+row.Probe.Slot+
                " skill="+row.Probe.Spec.Skill+" verdict="+verdict+" ap="+p.AP+","+after+" cost="+p.Cost+
                " fatigue="+p.Fatigue+","+a.getFatigue()+" from="+p.Before+" to="+vitals);
            if(this.m.SameTurnDagger && source=="party_A" && row.Probe.Slot==1)
            {
                local w=a.getItems().getItemAtSlot(c.ItemSlot.Mainhand);
                if(w==null || w.getID()!="weapon.dagger" || row.Probe.Spec.Skill!="actives.stab" ||
                    p.AP!=9 || after!=5 || p.Cost!=4 || (verdict!="HIT" && verdict!="MISS"))
                    throw "BB_COOP_BATCH_DAGGER_FIRST_REFUSED";
                local follow=clone row;
                follow.Probe={Id="same-turn-puncture",Spec={Skill="actives.puncture"}};
                this.m.Pending=this.attempt(follow,seed,c,now);
                this.m.Pending.FirstReceipt<-"first="+verdict;
                this.m.Pending.ProbeWeapon<-w;
                return;
            }
        }
        this.m.Seen[id]<-true;
        if(source=="enemy") this.m.Enemies++; else this.m.Players++;
        this.m.Pending=null;
        if(this.m.Seen.len()==32)
        {
            this.m.Stopped=true;
            report("BB_COOP_BATCH_NATIVE_COMPLETE friendly=16 enemy=16"+(this.m.Multi?" multiActions="+this.m.SeenActions:""));
            return;
        }
        if(!gate.permitAdvance(a,gate.m.LastEpoch)) throw "BB_COOP_BATCH_QA_ADVANCE_REFUSED";
        this.m.Waiting=id;
        bar.initNextTurn();
    }
};

