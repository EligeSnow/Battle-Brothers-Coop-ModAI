// Exact local source of an already granted tactical action. Does not grant,
// consume, serialize, instantiate or invoke skills. The reviewed action's
// local policy must provide an expected source kind (native/equip/bag).
this.coop_ability_origin <- {
    function code(_id)
    {
        if(typeof _id!="string" || _id.len()<9 || _id.len()>60 || _id.find("actives.")!=0) return false;
        foreach(c in _id)
            if(c!=46 && c!=95 && (c<97 || c>122) && (c<48 || c>57)) return false;
        return true;
    },

    function counter(_v,_max)
    {
        return (typeof _v=="integer" || typeof _v=="float") && _v>=0 &&
            _v<=_max && _v.tointeger()==_v;
    },

    function itemProof(item,slot,index,kind)
    {
        if(item==null || !("ClassNameHash" in item) || typeof item.ClassNameHash!="integer" ||
            item.getCurrentSlotType()!=slot || !this.counter(index,15) || (kind!="bag" && kind!="equip")) return null;
        local amount=item.getAmount(), cap=item.getAmountMax(),
            kt=this.new("scripts/coop_tactical_kit_state").capture(item);
        if(!this.counter(amount,1000) || !this.counter(cap,1000) || amount>cap || kt==null) return null;
        return {Token=(kind=="bag"?"B":"E")+","+slot+","+index+","+item.ClassNameHash+
            ","+amount+","+cap+","+kt.ammo+","+kt.ammoMax+","+kt.condition+","+kt.conditionMax,
            Ammo=kt.ammo,Amount=amount};
    }

    function capture(_actor,_id,_slots,_kind)
    {
        if (_actor==null || !_actor.isAlive() || !this.code(_id) ||
            (_kind!="native" && _kind!="equip" && _kind!="bag")) return null;
        local skills=_actor.getSkills(), inv=_actor.getItems();
        if (skills==null || inv==null) return null;
        local skill=skills.getSkillByID(_id);
        if (skill==null || skill.getID()!=_id || !skill.isActive()) return null;
        local src=skill.getItem();
        // Accessory actions such as bandaging keep a stock WeakTableRef.
        // Keep a stale reference distinct from an intrinsically itemless skill.
        if (_kind=="native") return src==null ? { Skill=skill, Token="N" } : null;
        if (src!=null && "isNull" in src && "get" in src)
        {
            if(src.isNull()) return null;
            src=src.get();
        }
        if (src==null || !("ClassNameHash" in src) || typeof src.ClassNameHash!="integer") return null;
        local slot=src.getCurrentSlotType(), sourceIndex=null;
        if (_kind=="bag")
        {
            if (slot!=_slots.Bag) return null;
            local n=inv.getUnlockedBagSlots();
            if (!this.counter(n,16)) return null;
            for(local i=0;i<n;++i)
            {
                if(inv.getItemAtBagSlot(i)!=src) continue;
                if(sourceIndex!=null) return null;
                sourceIndex=i;
            }
        }
        else
        {
            if ([_slots.Mainhand,_slots.Offhand,_slots.Accessory,_slots.Ammo].find(slot)==null) return null;
            local candidates=inv.getAllItemsAtSlot(slot);
            if(typeof candidates!="array" || candidates.len()>4) return null;
            foreach(i,item in candidates)
            {
                if(item!=src) continue;
                if(sourceIndex!=null) return null;
                sourceIndex=i;
            }
        }
        if (sourceIndex==null) return null;
        local proof=this.itemProof(src,slot,sourceIndex,_kind);
        if(proof==null) return null;
        return {Skill=skill,Token=proof.Token,Item=src,Amount=proof.Amount,Ammo=proof.Ammo,Index=sourceIndex};
    }
};
