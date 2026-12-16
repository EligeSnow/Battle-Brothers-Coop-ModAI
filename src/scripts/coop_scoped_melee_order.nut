// Bounded targeted order for a scoped fight. Both engines validate the actor,
// the same native target slot, and the pre-strike state independently.
this.coop_scoped_melee_order <- {
    m={Applied=null},
    function plan( _q, _const )
    {
        if (_q == null || _q.Gate == null || _q.Actor == null || _q.Active == null ||
            _q.Rows == null || _q.Enemies == null || _q.TargetTile == null ||
            _q.Gate.m.BattleId != _q.Battle || _q.Gate.m.LastEpoch != _q.Epoch ||
            !_q.Gate.validU64(_q.Epoch) || _q.Epoch == "0" ||
            (_q.Owner != "party_A" && _q.Owner != "party_B") ||
            typeof _q.Slot != "integer" || _q.Slot < 1 || _q.Slot > 64 ||
            typeof _q.TargetSlot != "integer" || _q.TargetSlot < 1 || _q.TargetSlot > 24 ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1 ||
            (_q.Skill != "actives.thrust" && _q.Skill != "actives.slash" &&
             _q.Skill != "actives.chop" && _q.Skill != "actives.stab" && _q.Skill != "actives.shoot_bolt" &&
             (!("AllowSplitMan" in _q) || !_q.AllowSplitMan || _q.Skill != "actives.split_man")))
            return null;

        local actor=_q.Actor, gate=_q.Gate, tile=_q.TargetTile;
        local allowed=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,actor,_q.Epoch)
            : gate.canRemoteOrder(_q.Active,actor,_q.Epoch);
        if (!allowed || !actor.isPlacedOnMap() || gate.ownerOf(actor.getID()) != _q.Owner ||
            tile.IsEmpty || !tile.IsDiscovered) return null;
        local target=tile.getEntity();
        if (target == null || !this.isKindOf(target,"actor") || !target.isAlive() ||
            !target.isPlacedOnMap() || actor.isAlliedWith(target)) return null;
        local mine=0, theirs=0;
        foreach (r in _q.Rows)
            if (r.Company == _q.Owner && r.Slot == _q.Slot && r.Actor != null &&
                r.Actor.getID() == actor.getID()) ++mine;
        foreach (r in _q.Enemies)
            if (r.Slot == _q.TargetSlot && r.Actor != null && r.Actor.getID() == target.getID()) ++theirs;
        if (mine != 1 || theirs != 1) return null;

        local skill=actor.getSkills().getSkillByID(_q.Skill);
        if (skill == null || !skill.isUsable() || !skill.isAffordable() || !skill.isInRange(tile) ||
            !skill.onVerifyTarget(actor.getTile(),tile)) return null;
        local ammo=null, weapon=null, count=-1;
        if (_q.Skill == "actives.shoot_bolt")
        {
            ammo=actor.getItems().getItemAtSlot(_const.ItemSlot.Ammo);
            weapon=actor.getItems().getItemAtSlot(_const.ItemSlot.Mainhand);
            if (ammo == null || weapon == null || !weapon.isLoaded() || !skill.isUsableOn(tile)) return null;
            count=ammo.getAmmo().tointeger();
            if (count < 1 || count > 100) return null;
        }
        local a=actor.getTile().SquareCoords, b=tile.SquareCoords;
        local ap=actor.getActionPoints(), fatigue=actor.getFatigue();
        local hp=target.getHitpoints(), head=target.getArmor(_const.BodyPart.Head).tointeger(),
            body=target.getArmor(_const.BodyPart.Body).tointeger();
        local wire="SA1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";target="+_q.TargetSlot+";nonce="+_q.Nonce+";skill="+_q.Skill+
            ";from="+a.X+","+a.Y+";to="+b.X+","+b.Y+";cost="+ap+","+fatigue+
            ";vitals="+hp+","+head+","+body;
        if (weapon != null) wire+=";ammo="+count+";loaded=1";
        return { Wire=wire, Skill=skill, Tile=tile, Target=target, Actor=actor, AP=ap, HP=hp,
            Head=head, Body=body, Ammo=ammo, Count=count, Weapon=weapon };
    },

    function apply( _q, _receipt, _const, _seedForFixture=null )
    {
        if (_receipt == null || typeof _receipt != "string" || _receipt.len() > 260) return null;
        local plan=this.plan(_q,_const);
        if (plan == null || plan.Wire != _receipt) return null;
        if (this.m.Applied == null) this.m.Applied={};
        if (_q.Owner in this.m.Applied && this.m.Applied[_q.Owner] >= _q.Nonce) return null;
        this.m.Applied[_q.Owner] <- _q.Nonce;
        // A deterministic seed is optional and supplied only by the isolated
        // scenario, not by a remote player's requested bytes.
        if (_seedForFixture != null) _seedForFixture(_receipt);
        plan.Skill.use(plan.Tile);
        return plan;
    }
};
