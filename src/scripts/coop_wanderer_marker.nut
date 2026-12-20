// A display-only view of a host observation, not an interactable world unit.
this.coop_wanderer_marker <- this.inherit("scripts/coop_remote_party", {
    m={HostObservation=null, Family=0},

    function bindObservation( _id, _family )
    {
        if (_id <= 0 || _family < 1 || _family > 7 || this.m.HostObservation != null) return false;
        this.m.HostObservation=_id;
        this.m.Family=_family;
        local brushes=["figure_bandit_01","figure_civilian_01","figure_werewolf_01",
            "figure_mercenary_01","figure_southern_01","figure_noble_01","figure_militia_01"];
        local names=["Hostile company","Neutral company","Beasts","Mercenary company",
            "City-state patrol","Noble patrol","Militia patrol"];
        this.getSprite("body").setBrush(brushes[_family-1]);
        this.getSprite("banner").Visible=false;
        this.setName(names[_family-1]);
        return true;
    },

    function getObservationFamily() { return this.m.Family; }
});

