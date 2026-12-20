// One stock Spearwall reaction on an in-progress native movement. This
// observer does not start a walk, select an attack or alter the native result.
this.coop_native_spearwall_entry_lease <- {
    function nominate(mover,from,to,rows,k){
        if(mover==null||from==null||to==null||rows==null||!mover.isAlive()||
           !mover.isPlacedOnMap()||mover.getTile().ID!=from.ID||!to.IsEmpty||
           from.getDistanceTo(to)!=1||from.Level!=to.Level||
           from.hasZoneOfControlOtherThan(mover.getAlliedFactions()))return null;
        local known=0,plan=null;
        foreach(row in rows){
            local guard=row.Actor;
            if(guard==null||!guard.isAlive()||!guard.isPlacedOnMap()||
               guard.isAlliedWith(mover)||guard.getTile().getDistanceTo(to)!=1)continue;
            if(guard.isExertingZoneOfControl())++known;
            if(!guard.onMovementInZoneOfControl(mover,true))continue;
            if(plan!=null||guard.getTile().Level!=to.Level||from.getDistanceTo(guard.getTile())!=2||
               !guard.getSkills().hasSkill("effects.spearwall"))return null;
            local main=guard.getItems().getItemAtSlot(k.ItemSlot.Mainhand),
                sk=guard.getSkills().getAttackOfOpportunity();
            if(main==null||sk==null||sk.getID()!="actives.thrust")return null;
            plan={Guard=guard,Mover=mover,From=from,To=to,Main=main,Strike=sk,
                Owner=row.Company,Slot=row.Slot,Result=null,Tape=null,Finished=null,Closed=false};
        }
        if(to.getZoneOfControlCountOtherThan(mover.getAlliedFactions())>known)return null;
        return plan;
    },
    function arm(p,root,k,codec,tape=null,watchFinish=false,battle=null){
        if(p==null||root==null||codec==null||p.Closed||p.Result!=null||
           !p.Mover.isAlive()||!p.Guard.isAlive()||
           (watchFinish&&(typeof battle!="string"||"CoopScopedNativeRecoilEnd" in root)))return null;
        local guard=p.Guard,actor=p.Mover,skill=p.Strike,old=skill.useForFree,w=null;
        if(watchFinish)
        {
            w={Battle=battle,Owns=@(a) a!=null&&a.getID()==actor.getID()};
            w.Record<-function(a,tile,kind){
                // Only the engine's involuntary finish, after its stock
                // callback. The ordinary entry step also finishes naturally.
                if(p.Closed||p.Result!=true||kind!=k.Tactical.MovementType.Involuntary)return;
                if(!w.Owns(a)||tile==null||tile.ID!=p.From.ID||p.Finished!=null)
                {
                    p.Finished=false;
                    return;
                }
                p.Finished={AP=a.getActionPoints(),Fat=a.getFatigue(),ID=tile.ID};
            };
            root.CoopScopedNativeRecoilEnd<-w;
        }
        local capture=null;
        capture=function(tile){
            if(p.Closed||p.Result!=null||tile==null||tile.ID!=p.To.ID||!tile.IsOccupiedByActor||
               tile.getEntity().getID()!=actor.getID()||guard.getItems().getItemAtSlot(k.ItemSlot.Mainhand)!=p.Main||
               guard.getSkills().getAttackOfOpportunity()!=skill)throw "scoped-entry-reaction-foreign-call";
            local value=codec.run(root.Math,@() old.call(skill,tile),tape,null,true);
            if(typeof value.Result!="bool")throw "scoped-entry-reaction-result";
            p.Result=value.Result;p.Tape=value.Tape;
            if(watchFinish&&skill.useForFree==capture)skill.useForFree=old;
            return p.Result;
        };
        skill.useForFree=capture;
        local close=function(){
            if(!p.Closed){
                if(skill.useForFree==capture)skill.useForFree=old;
                p.Closed=true;
            }
            if(w!=null&&"CoopScopedNativeRecoilEnd" in root&&root.CoopScopedNativeRecoilEnd==w)
                delete root.CoopScopedNativeRecoilEnd;
        };
        if(w!=null)w.Close<-close;
        return close;
    }
};
