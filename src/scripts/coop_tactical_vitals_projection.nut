// Narrow projection into a newly spawned QA tactical actor.
// Do not deserialize peer classes, arbitrary paths or callback payloads here.
this.coop_tactical_vitals_projection <- {
    function valid( _entry )
    {
        if (typeof _entry != "table") return false;
        foreach (key in ["hp", "hpMax", "apMax", "fatigue", "fatigueMax"])
        {
            if (!(key in _entry) || typeof _entry[key] != "integer")
                return false;
        }
        // Bounds are conservative for this exact fixture, not a game-wide cap.
        return _entry.hp > 0 && _entry.hp <= _entry.hpMax &&
            _entry.hpMax <= 300 && _entry.apMax >= 4 && _entry.apMax <= 20 &&
            _entry.fatigue >= 0 && _entry.fatigue <= _entry.fatigueMax &&
            _entry.fatigueMax >= 20 && _entry.fatigueMax <= 300;
    },
    function key( _entry )
    {
        if (!this.valid(_entry)) return null;
        return _entry.hp + "," + _entry.hpMax + "," + _entry.apMax +
            "," + _entry.fatigue + "," + _entry.fatigueMax;
    },
    // RM1/RM2 carry serialized skill class hashes, never peer paths.
    function restoreRecover(_skills,_entry)
    {
        if (!("skills" in _entry) || _entry.skills.len()==0) return true;
        local recover=this.new("scripts/skills/perks/perk_recover");
        if (recover==null || recover.getID()!="perk.recover" || typeof recover.ClassNameHash!="integer") return false;
        local found=0;
        foreach(h in _entry.skills) if(h==recover.ClassNameHash) ++found;
        if(found==0) return !_skills.hasSkill("perk.recover") && !_skills.hasSkill("actives.recover");
        if(found!=1) return false;
        if(!_skills.hasSkill("perk.recover")) _skills.add(recover);
        return _skills.hasSkill("perk.recover") && _skills.hasSkill("actives.recover");
    },

    function apply( _actor, _entry )
    {
        if (_actor == null || !this.valid(_entry) || !_actor.isAlive())
            return null;
        local bprops = _actor.getBaseProperties(), skills = _actor.getSkills();
        if (!this.restoreRecover(skills,_entry)) return null;
        // Keep the fixture equipment. Compensate for its effective stamina
        // changes, then measure using the same game getters as the sender.
        skills.update();
        bprops.Hitpoints += _entry.hpMax - _actor.getHitpointsMax();
        bprops.ActionPoints += _entry.apMax - _actor.getActionPointsMax();
        bprops.Stamina += _entry.fatigueMax - _actor.getFatigueMax();
        if (bprops.Hitpoints <= 0 || bprops.ActionPoints <= 0 || bprops.Stamina <= 0)
            return null;
        skills.update();
        if (_actor.getHitpointsMax() != _entry.hpMax ||
            _actor.getActionPointsMax() != _entry.apMax ||
            _actor.getFatigueMax() != _entry.fatigueMax)
        {
            this.logWarning("COOP_QA_CAMPAIGN_VITALS_MAXIMA expected=" + _entry.hpMax + "," +
                _entry.apMax + "," + _entry.fatigueMax + " actual=" + _actor.getHitpointsMax() + "," +
                _actor.getActionPointsMax() + "," + _actor.getFatigueMax());
            return null;
        }
        _actor.setHitpoints(_entry.hp);
        _actor.setActionPoints(_entry.apMax); // vanilla starts a round at its maximum
        _actor.setFatigue(_entry.fatigue);
        local actual = [_actor.getHitpoints(), _actor.getHitpointsMax(),
            _actor.getActionPointsMax(), _actor.getFatigue(), _actor.getFatigueMax()];
        local expected = [_entry.hp, _entry.hpMax, _entry.apMax, _entry.fatigue, _entry.fatigueMax];
        for (local i = 0; i < actual.len(); i = ++i)
        {
            if (actual[i] != expected[i])
            {
                this.logWarning("COOP_QA_CAMPAIGN_VITALS_MISMATCH field=" + i +
                    " expected=" + expected[i] + " actual=" + actual[i]);
                return null;
            }
        }
        // Vanilla getters can return an integral float; canonicalize only
        // after checking the value, not by truncating a fractional mismatch.
        return this.key(_entry);
    }
};
