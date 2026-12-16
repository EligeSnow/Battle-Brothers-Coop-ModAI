// A guest-only visual marker. It never acts, fights or serializes into saves.
this.coop_remote_hostile_marker <- this.inherit("scripts/coop_remote_party", {
    m = { HostileHostId=null },
    function onInit()
    {
        this.coop_remote_party.onInit();
        this.getSprite("body").setBrush("figure_bandit_01");
        this.setName("Hostile company");
    },
    function bindHostile( _hostId )
    {
        if (this.m.HostileHostId != null) return this.m.HostileHostId == _hostId;
        if (typeof _hostId != "string" || _hostId == "0") return false;
        this.m.HostileHostId=_hostId;
        return true;
    },
    function getCoopHostileId() { return this.m.HostileHostId; }
});
