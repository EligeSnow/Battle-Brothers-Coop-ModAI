// Mod-only subtype: the stock class still chooses and performs the strike.
this.coop_scoped_departure_thug <- this.inherit("scripts/entity/tactical/enemies/bandit_thug", {
    function coopHasDepartureWitness() { return true; },

    function onAttackOfOpportunity( _entity, _isOnEnter )
    {
        local scope=this.getroottable();
        local mark="CoopScopedDepartureWitness" in scope ? scope.CoopScopedDepartureWitness : null;
        if (mark != null) mark(this,_entity,_isOnEnter,false);
        local fired=this.bandit_thug.onAttackOfOpportunity(_entity,_isOnEnter);
        if (mark != null) mark(this,_entity,_isOnEnter,true,fired);
        return fired;
    }
});
