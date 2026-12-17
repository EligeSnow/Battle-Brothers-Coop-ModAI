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
             _q.Skill != "actives.bash" && _q.Skill != "actives.knock_back" &&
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
        local secondary=_q.Skill == "actives.knock_back" || _q.Skill == "actives.bash";
        if (secondary)
        {
            local before=this.secondaryState(target);
            if (before == null) return null;
            if (_q.Skill == "actives.knock_back")
            {
                local shield=actor.getItems().getItemAtSlot(_const.ItemSlot.Offhand);
                if (shield == null || !shield.isItemType(_const.Items.ItemType.Shield)) return null;
                local dest=skill.findTileToKnockBackTo(actor.getTile(),tile);
                // No viable tile is a native no-push case, not a bypass of
                // the stock skill; tie both peers to the same decision.
                wire+=";push="+(dest == null ? "-" : dest.SquareCoords.X+","+dest.SquareCoords.Y+","+dest.Level);
            }
            wire+=";targetState="+before;
        }
        return { Wire=wire, Skill=skill, Tile=tile, Target=target, Actor=actor, AP=ap, HP=hp,
            Head=head, Body=body, Ammo=ammo, Count=count, Weapon=weapon, Secondary=secondary };
    },

    function secondaryState( _target )
    {
        if (!_target.isAlive()) return "dead";
        if (!_target.isPlacedOnMap()) return null;
        local tile=_target.getTile(), skills=_target.getSkills();
        if (tile == null || skills == null) return null;
        local effects=0, i=0;
        foreach (id in ["effects.shieldwall","effects.spearwall","effects.riposte","effects.staggered"])
        {
            if (skills.hasSkill(id)) effects=effects | (1 << i);
            ++i;
        }
        return tile.SquareCoords.X+","+tile.SquareCoords.Y+","+tile.Level+","+
            _target.getFatigue()+","+_target.getMoraleState()+","+effects;
    },

    function stanceEffect( _id )
    {
        if (_id == "actives.spearwall") return "effects.spearwall";
        if (_id == "actives.shieldwall") return "effects.shieldwall";
        return null;
    },

    function planStance( _q )
    {
        local a=_q.Actor, gate=_q.Gate, effect=this.stanceEffect(_q.Skill);
        if (a == null || gate == null || effect == null || _q.TargetTile == null ||
            typeof _q.Nonce != "integer" || _q.Nonce < 1 || _q.Epoch == "0" ||
            gate.m.BattleId != _q.Battle || gate.m.LastEpoch != _q.Epoch ||
            !a.isAlive() || !a.isPlacedOnMap() || gate.ownerOf(a.getID()) != _q.Owner) return null;
        local permitted=_q.Owner == gate.m.LocalCompany ? gate.canLocalOrder(_q.Active,a,_q.Epoch) :
            gate.canRemoteOrder(_q.Active,a,_q.Epoch);
        local tile=a.getTile();
        if (!permitted || tile == null || tile.ID != _q.TargetTile.ID) return null;
        local skill=a.getSkills().getSkillByID(_q.Skill);
        if (skill == null || skill.isTargeted() || !skill.isUsable() || !skill.isAffordable() ||
            !skill.isUsableOn(tile) || a.getSkills().hasSkill(effect)) return null;
        local ap=a.getActionPoints(), fat=a.getFatigue(), pos=tile.SquareCoords;
        local wire="SU1;battle="+_q.Battle+";epoch="+_q.Epoch+";actor="+_q.Owner+":"+_q.Slot+
            ";nonce="+_q.Nonce+";skill="+_q.Skill+";at="+pos.X+","+pos.Y+";cost="+ap+","+fat;
        return { Wire=wire, Actor=a, Skill=skill, Tile=tile, AP=ap, Effect=effect };
    },

    function applyStance( _q, _receipt, _seed=null )
    {
        local plan=this.planStance(_q);
        if (plan == null || plan.Wire != _receipt || !this.admitNonce(_q)) return null;
        if (_seed != null) _seed(_receipt);
        plan.Skill.use(plan.Tile);
        return plan;
    },

    function admitNonce( _q )
    {
        if (this.m.Applied == null) this.m.Applied={};
        if (_q.Owner in this.m.Applied && this.m.Applied[_q.Owner] >= _q.Nonce) return false;
        this.m.Applied[_q.Owner] <- _q.Nonce;
        return true;
    },

    function apply( _q, _receipt, _const, _seedForFixture=null )
    {
        if (_receipt == null || typeof _receipt != "string" || _receipt.len() > 260) return null;
        local plan=this.plan(_q,_const);
        if (plan == null || plan.Wire != _receipt || !this.admitNonce(_q)) return null;
        // A deterministic seed is optional and supplied only by the isolated
        // scenario, not by a remote player's requested bytes.
        if (_seedForFixture != null) _seedForFixture(_receipt);
        plan.Skill.use(plan.Tile);
        return plan;
    }
};
