// Commit native post-battle state to the matching local company only.
// Compare each fallen slot and keep gear updates scoped to surviving actors.
this.coop_scoped_survivor_state <- {
    function health( _hp, _cap )
    {
        local a=typeof _hp, b=typeof _cap;
        return (a == "integer" || a == "float") && (b == "integer" || b == "float") &&
            _cap >= 1 && _cap <= 300 && _hp >= 1 && _hp <= _cap &&
            _hp.tointeger() == _hp && _cap.tointeger() == _cap;
    },

    function capture( _rows, _retreatRoster=null )
    {
        if (typeof _rows != "array" || _rows.len() < 2 || _rows.len() > 128) return null;
        local itemCodec=this.new("scripts/coop_tactical_kit_state"),
            itemState=this.new("scripts/coop_tactical_gear_result");
        local by={ party_A=[], party_B=[] }, seen={}, canon="", offmap={};
        if (_retreatRoster != null)
            foreach (a in _retreatRoster.getAll())
            {
                if (a == null || !a.isAlive() || a.isPlacedOnMap() || a.getID() in offmap) return null;
                offmap[a.getID()] <- true;
            }
        foreach (row in _rows)
        {
            if (!(row.Company in by) || row.Slot != by[row.Company].len()+1 || row.Slot > 64 ||
                typeof row.WorldActorId != "integer" || row.WorldActorId == 0 ||
                typeof row.NameHex != "string" || row.NameHex.len() == 0 ||
                row.Actor == null) return null;
            local identity=row.Company+":"+row.WorldActorId;
            if (identity in seen) return null;
            seen[identity] <- true;
            if (!row.Actor.isAlive())
            {
                // A dead actor can retain its last grid position until the
                // local death animation clears it. That is not a survivor.
                if (row.Actor.getID() in offmap) return null;
                by[row.Company].push({Id=row.WorldActorId,Name=row.NameHex,Fallen=true});
                canon+=";"+identity+","+row.Slot+","+row.NameHex+",fallen";
                continue;
            }
            local detached=!row.Actor.isPlacedOnMap();
            if (detached && !(row.Actor.getID() in offmap)) return null;
            if (detached) delete offmap[row.Actor.getID()];
            local actor=row.Actor, hp=actor.getHitpoints(), cap=actor.getHitpointsMax();
            local entries=itemState.items(actor,itemCodec), rest=[];
            if (!this.health(hp,cap) || entries == null) return null;
            foreach (entry in entries) rest.push({state=entry.state});
            by[row.Company].push({ Id=row.WorldActorId, Name=row.NameHex, HP=hp.tointeger(), Cap=cap.tointeger(), Gear=rest });
            canon+=";"+identity+","+row.Slot+","+row.NameHex+","+hp.tointeger()+","+cap.tointeger()+","+
                (detached ? "retreated" : "present")+"|"+itemState.key(rest);
        }
        if (by.party_A.len() == 0 || by.party_B.len() == 0 || offmap.len() != 0) return null;
        local digest=0;
        for (local i=0;i<canon.len();++i) digest=(digest*37+canon[i])%65521;
        return { By=by, Digest=digest };
    },

    function prepareOwn( _settled, _role, _worldRoster )
    {
        if (_settled == null || !(_role in _settled.By) || _worldRoster == null) return null;
        local wanted=_settled.By[_role], here=_worldRoster.getAll();
        if (here.len() != wanted.len()) return null;
        local names=this.new("scripts/coop_tactical_roster_manifest"),
            itemCodec=this.new("scripts/coop_tactical_kit_state"),
            itemState=this.new("scripts/coop_tactical_gear_result");
        local hpOps=[], edits=[], fallen=[], armorLost=0, hpLost=0;
        for (local i=0;i<here.len();++i)
        {
            local actor=here[i], target=wanted[i];
            if (actor == null || !actor.isAlive() || actor.getID() != target.Id ||
                names.hexName(actor.getName()) != target.Name) return null;
            if ("Fallen" in target && target.Fallen)
            {
                fallen.push({Actor=actor,ID=target.Id});
                continue;
            }
            if (actor.getHitpointsMax() != target.Cap ||
                !this.health(actor.getHitpoints(),target.Cap) || !this.health(target.HP,target.Cap) ||
                target.HP > actor.getHitpoints()) return null;
            hpLost+=actor.getHitpoints()-target.HP;
            hpOps.push({Actor=actor,Before=actor.getHitpoints(),After=target.HP});
            local entries=itemState.items(actor,itemCodec);
            if (entries == null || entries.len() != target.Gear.len()) return null;
            for (local j=0;j<entries.len();++j)
            {
                local before=entries[j].state, after=target.Gear[j].state;
                if (before.slot != after.slot || before.classHash != after.classHash ||
                    before.conditionMax != after.conditionMax || before.ammoMax != after.ammoMax ||
                    !itemCodec.valid(after) || after.condition > before.condition || after.ammo > before.ammo)
                    return null;
                if (before.slot == this.Const.ItemSlot.Body || before.slot == this.Const.ItemSlot.Head)
                    armorLost+=before.condition-after.condition;
                if (before.condition != after.condition || before.ammo != after.ammo)
                    edits.push({object=entries[j].actorItem,before=before,after=after});
            }
        }
        if (hpOps.len() == 0) return null; // no empty company in the preview
        return { Gear={codec=itemCodec,edits=edits}, Health=hpOps, HP=hpLost, Armor=armorLost, Fallen=fallen };
    },

    function apply( _plan )
    {
        if (_plan == null || "Applied" in _plan) return false;
        local gear=this.new("scripts/coop_tactical_gear_result");
        if (!gear.apply(_plan.Gear)) return false;
        foreach (op in _plan.Health)
        {
            op.Actor.setHitpoints(op.After);
            if (op.Actor.getHitpoints() != op.After)
            {
                this.rollback(_plan);
                return false;
            }
        }
        _plan.Applied <- true;
        return true;
    },

    function removeFallen( _plan, _roster )
    {
        if (_plan == null || _roster == null || !("Applied" in _plan) || "Pruned" in _plan) return false;
        // The local roster is still the pre-battle roster. Verify all the
        // identities before removing any of the confirmed native casualties.
        local original=_roster.getSize(), entries=_roster.getAll(), found={};
        if (original != _plan.Health.len()+_plan.Fallen.len() || _plan.Health.len() < 1) return false;
        foreach (actor in entries) found[actor.getID()] <- actor;
        foreach (loss in _plan.Fallen)
            if (!(loss.ID in found) || found[loss.ID] != loss.Actor) return false;
        foreach (loss in _plan.Fallen) _roster.remove(loss.Actor);
        if (_roster.getSize() != _plan.Health.len()) return false;
        local remaining={};
        foreach (actor in _roster.getAll()) remaining[actor.getID()] <- true;
        foreach (loss in _plan.Fallen) if (loss.ID in remaining) return false;
        _plan.Pruned <- true;
        return true;
    },

    function witnessOwn( _worldRoster )
    {
        if (_worldRoster == null || _worldRoster.getSize() < 1 || _worldRoster.getSize() > 64) return null;
        local itemCodec=this.new("scripts/coop_tactical_kit_state"),
            itemState=this.new("scripts/coop_tactical_gear_result"), wire="STATE1";
        foreach (actor in _worldRoster.getAll())
        {
            if (actor == null || !actor.isAlive() || !this.health(actor.getHitpoints(),actor.getHitpointsMax())) return null;
            local entries=itemState.items(actor,itemCodec);
            if (entries == null) return null;
            wire+=";"+actor.getHitpoints().tointeger()+","+actor.getHitpointsMax().tointeger()+"|"+itemState.key(entries);
            if (wire.len() > 2048) return null;
        }
        return wire;
    },

    function rollback( _plan )
    {
        this.new("scripts/coop_tactical_gear_result").rollback(_plan.Gear);
        foreach (op in _plan.Health) op.Actor.setHitpoints(op.Before);
    }
};
