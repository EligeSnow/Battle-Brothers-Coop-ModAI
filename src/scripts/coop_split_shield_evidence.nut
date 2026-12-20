// Exact stock Split Shield side effect. Stock skill.use still applies the
// blow. Capture both shield durability and Overwhelm on the defender.
this.coop_split_shield_evidence <- {
    function defender(_target,_const)
    {
        if (_target==null || !_target.isAlive() || !_target.isPlacedOnMap()) return null;
        local inv=_target.getItems(), skills=_target.getSkills();
        if (inv==null || skills==null) return null;
        local item=inv.getItemAtSlot(_const.ItemSlot.Offhand);
        local classId=0, condition=0;
        if (item!=null && item.isItemType(_const.Items.ItemType.Shield))
        {
            local c=item.getCondition();
            if ((typeof c!="float" && typeof c!="integer") || !(c>=0 && c<=3000) ||
                typeof item.ClassNameHash!="integer") return null;
            // A broken shield is equivalent to no shield for subsequent orders.
            if (c>0)
            {
                classId=item.ClassNameHash;
                condition=(c*100.0+0.5).tointeger();
                if (classId==0 || condition<=0) return null;
            }
        }
        local overlap=skills.getSkillByID("effects.overwhelmed");
        local stacks=overlap==null?0:overlap.m.Count;
        if (typeof stacks!="integer" || stacks<0 || stacks>128) return null;
        return {Shield=classId,Condition=condition,Token=classId+","+condition+","+stacks};
    },

    function attacker(_actor,_skill,_const)
    {
        // The actual granting item must still be equipped in the main hand.
        local origin=this.new("scripts/coop_ability_origin");
        local active=origin.capture(_actor,"actives.split_shield",_const.ItemSlot,"equip");
        if(active==null || active.Skill!=_skill ||
           active.Item!=_actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand)) return null;
        local d=active.Item.getShieldDamage(), p=_actor.getCurrentProperties();
        if(!origin.counter(d,500) || d==0 || p==null || typeof p.IsSpecializedInAxes!="bool") return null;
        local mastery=("ApplyAxeMastery" in _skill.m) && _skill.m.ApplyAxeMastery && p.IsSpecializedInAxes;
        local overwhelm=_actor.getSkills().hasSkill("perk.overwhelm");
        return active.Token+","+d+","+(mastery?1:0)+","+(overwhelm?1:0);
    }
};
