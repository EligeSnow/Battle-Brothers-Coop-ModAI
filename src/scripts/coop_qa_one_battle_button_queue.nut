// QA bookkeeping only. Does not dispatch local or remote commands or fake
// receipts. Every acknowledged effect belongs to the same battle identity.
this.coop_qa_one_battle_button_queue <- {
    m={Battle=null,Phase=1,Phases=0,Tasks=null,Total=0,Done=0,Receipts=null},

    function configure(battle,plan,maxSlot)
    {
        if(this.m.Battle!=null || typeof battle!="string" || battle=="0" ||
           typeof plan!="array" || plan.len()<2 || plan.len()>300 ||
           typeof maxSlot!="integer" || maxSlot<1 || maxSlot>12) return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if(!codec.boundedDecimal(battle,"18446744073709551615")) return false;
        local task={}, unique={}, high=0;
        foreach(r in plan)
        {
            if(typeof r!="table" || (r.Role!="party_A" && r.Role!="party_B") ||
               typeof r.Phase!="integer" || r.Phase<1 || r.Phase>30 ||
               typeof r.ActorSlot!="integer" || r.ActorSlot<1 || r.ActorSlot>maxSlot ||
               typeof r.Skill!="string" || r.Skill.len()>80 || r.Skill.find("actives.")!=0) return false;
            local id=r.Role+"|"+r.Skill;
            if(id in unique) return false;
            unique[id]<-true;
            local index=r.Phase.tostring();
            if(!(index in task)) task[index]<-{ party_A={},party_B={},Pending=0 };
            local group=task[index], slots=group[r.Role], slot=r.ActorSlot.tostring();
            if(!(slot in slots)) slots[slot]<-{At=0,Rows=[]};
            slots[slot].Rows.push(clone r);
            ++group.Pending;
            if(r.Phase>high) high=r.Phase;
        }
        for(local i=1;i<=high;++i)
        {
            local k=i.tostring();
            if(!(k in task) || task[k].party_A.len()==0 || task[k].party_B.len()==0) return false;
        }
        this.m.Battle=battle;this.m.Phases=high;this.m.Tasks=task;
        this.m.Total=plan.len();this.m.Receipts={};
        return true;
    },

    function peek(battle,role,slot)
    {
        if(this.m.Battle==null || this.m.Battle!=battle ||
           (role!="party_A" && role!="party_B") || this.m.Phase>this.m.Phases) return null;
        local group=this.m.Tasks[this.m.Phase.tostring()][role], key=slot.tostring();
        if(!(key in group)) return null;
        local q=group[key];
        return q.At<q.Rows.len() ? clone q.Rows[q.At]:null;
    },

    function applied(battle,role,slot,skill,nonce,result)
    {
        local r=this.peek(battle,role,slot);
        // Caller can only supply an acknowledged native result. Presence
        // of a button / a transport enqueue / a rejected attempt is not proof.
        if(r==null || skill!=r.Skill || typeof nonce!="string" || nonce=="" ||
           (result!="HIT" && result!="MISS" && result!="VERIFIED_EFFECT")) return false;
        local receipt=role+"|"+nonce;
        if(receipt in this.m.Receipts) return false;
        local phase=this.m.Tasks[this.m.Phase.tostring()];
        this.m.Receipts[receipt]<-{Role=role,Skill=skill,Phase=this.m.Phase,Result=result};
        ++phase[role][slot.tostring()].At;
        --phase.Pending;
        ++this.m.Done;
        return true;
    },

    function nextPhase(battle)
    {
        if(this.m.Battle==null || this.m.Battle!=battle || this.m.Phase>this.m.Phases ||
           this.m.Tasks[this.m.Phase.tostring()].Pending!=0) return false;
        ++this.m.Phase;
        return true;
    },

    function complete(battle)
    {
        return this.m.Battle!=null && this.m.Battle==battle && this.m.Done==this.m.Total &&
            this.m.Phase==this.m.Phases+1;
    }
};