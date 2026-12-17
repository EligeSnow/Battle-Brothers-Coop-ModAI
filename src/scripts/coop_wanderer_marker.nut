// A display-only view of a host observation, not an interactable world unit.
this.coop_wanderer_marker <- this.inherit("scripts/coop_remote_party", {
    m={HostObservation=null, Family=0},

    function bindObservation( _id, _family )
    {
        if (_id <= 0 || _family < 1 || _family > 3 || this.m.HostObservation != null) return false;
        this.m.HostObservation=_id;
        this.m.Family=_family;
        local brushes=["figure_bandit_01","figure_civilian_01","figure_werewolf_01"];
        local names=["Hostile company","Neutral company","Beasts"];
        this.getSprite("body").setBrush(brushes[_family-1]);
        this.getSprite("banner").Visible=false;
        this.setName(names[_family-1]);
        return true;
    },

    function getObservationFamily() { return this.m.Family; }
});
