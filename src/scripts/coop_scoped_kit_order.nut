// Bounded tactical kit actions: reload stock ranged equipment or exchange one main-hand
// weapon with an exact bag slot (no ground loot or offhand changes).
this.coop_scoped_kit_order <- {
    function exchange( _actor, _bag, _const )
    {
        local items=_actor.getItems(), main=_const.ItemSlot.Mainhand;
        if (_bag < 0 || _bag >= items.getUnlockedBagSlots()) return false;
        local old=items.getItemAtSlot(main), spare=items.getItemAtBagSlot(_bag);
        if (old == null || spare == null || !old.isAllowedInBag() || spare.getSlotType() != main ||
            items.getItemAtSlot(_const.ItemSlot.Offhand) != null) return false;
        if (!items.unequip(old)) return false;
        if (!items.removeFromBagSlot(_bag))
        {
            items.equip(old);
            return false;
        }
        if (!items.equip(spare))
        {
            items.addToBag(spare,_bag);
            items.equip(old);
            return false;
        }
        if (!items.addToBag(old,_bag))
        {
            items.unequip(spare);
            items.addToBag(spare,_bag);
            items.equip(old);
            return false;
        }
        return items.getItemAtSlot(main) == spare && items.getItemAtBagSlot(_bag) == old;
    },

    function plan( _kind, _q, _const )
    {
        local a=_q.Actor, gate=_q.Gate;
        if (a == null || _q.Nonce < 1 || _q.Epoch == "0" || gate.m.LastEpoch != _q.Epoch ||
            gate.m.BattleId != _q.Battle || !a.isAlive() || !a.isPlacedOnMap()) return null;
        local allowed=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,a,_q.Epoch) :
            gate.canRemoteOrder(_q.Active,a,_q.Epoch);
        if (!allowed) return null;
        local items=a.getItems(), main=items.getItemAtSlot(_const.ItemSlot.Mainhand);
        if (main == null) return null;
        local ap=a.getActionPoints(), fat=a.getFatigue();
        local prefix="SK1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";kind="+_kind+";bag="+(_kind == "swap" ? _q.Skill : "-")+
            ";ap="+ap+";fat="+fat+";main="+main.ClassNameHash;
        if (_kind == "swap")
        {
            local bag=_q.Skill;
            if (typeof bag != "integer" || bag < 0 || bag > 15 || bag >= items.getUnlockedBagSlots() ||
                items.getItemAtSlot(_const.ItemSlot.Offhand) != null) return null;
            local spare=items.getItemAtBagSlot(bag);
            if (spare == null || spare.getSlotType() != _const.ItemSlot.Mainhand ||
                !main.isAllowedInBag() || !spare.isChangeableInBattle() || !items.isActionAffordable([main,spare])) return null;
            local kit=this.new("scripts/coop_tactical_kit_state");
            local a1=kit.capture(main), a2=kit.capture(spare);
            if (a1 == null || a2 == null) return null;
            return { Wire=prefix+";spare="+spare.ClassNameHash+";condition="+a1.condition+","+a2.condition+
                ";cost="+items.getActionCost([main,spare]), Main=main, Spare=spare, AP=ap,
                Cost=items.getActionCost([main,spare]) };
        }
        local powder=_kind=="reload-powder";
        if (_kind!="reload" && !powder) return null;
        if(powder&&(!("AllowBoundedHandgonneReload" in _q)||!_q.AllowBoundedHandgonneReload||
           (main.getID()!="weapon.handgonne"&&main.getID()!="weapon.named_handgonne")))return null;
        local reload=a.getSkills().getSkillByID(powder?"actives.reload_handgonne":"actives.reload_bolt"), tile=a.getTile(),
            ammo=items.getItemAtSlot(_const.ItemSlot.Ammo);
        local bound=reload!=null&&powder?reload.getItem():null;
        if (reload == null || !reload.isUsable() || !reload.isAffordable() || !reload.isUsableOn(tile) ||
            ammo == null || main.isLoaded() || ammo.getAmmo() < 1 ||
            (powder && (ammo.getAmmoType()!=_const.Items.AmmoType.Powder || bound==null || bound.getInstanceID()!=main.getInstanceID()))) return null;
        return {Wire=prefix+";ammo="+ammo.getAmmo().tointeger(), Main=main, Ammo=ammo,
            Count=ammo.getAmmo().tointeger(), Skill=reload, Tile=tile, AP=ap};
    },

    function apply( _kind, _q, _const, _wire )
    {
        local p=this.plan(_kind,_q,_const);
        if (p == null || p.Wire != _wire) return null;
        local a=_q.Actor, items=a.getItems();
        if (_kind == "swap")
        {
            local slack=a.getFatigueMax()-a.getFatigue();
            if (!this.exchange(a,_q.Skill,_const)) return null;
            a.setFatigue(a.getFatigueMax()-slack);
            items.payForAction([p.Main,p.Spare]);
            if (a.getActionPoints() != p.AP-p.Cost) return null;
            return {AP=a.getActionPoints(), Fat=a.getFatigue(),
                Main=p.Spare.ClassNameHash, Spare=p.Main.ClassNameHash};
        }
        p.Skill.use(p.Tile);
        if (!p.Main.isLoaded() || p.Ammo.getAmmo().tointeger() != p.Count-1 || a.getActionPoints() >= p.AP)
            return null;
        return { AP=a.getActionPoints(), Fat=a.getFatigue(), Ammo=p.Ammo.getAmmo().tointeger() };
    }
};

