// An explicit local choice for one offered QA encounter. This event is
// special-only and never participates in random campaign event selection.
this.coop_battle_offer_event <- this.inherit("scripts/events/event", {
    m = {},
    function create()
    {
        this.m.ID = "event.bbcoop_battle_offer";
        this.m.IsSpecial = true;
        this.m.Screens.push({
            ID = "A",
            Text = "A hostile company is nearby. Both companies must accept before entering the shared battle.",
            Image = "",
            Banner = "",
            List = [],
            Characters = [],
            function start( _event ) {},
            Options = [
                {
                    Text = "Join battle",
                    function getResult( _event )
                    {
                        local root = this.getroottable();
                        if ("CoopQAEncounterDecision" in root && root.CoopQAEncounterDecision == null)
                            root.CoopQAEncounterDecision = true;
                        return 0;
                    }
                },
                {
                    Text = "Not now",
                    function getResult( _event )
                    {
                        local root = this.getroottable();
                        if ("CoopQAEncounterDecision" in root && root.CoopQAEncounterDecision == null)
                            root.CoopQAEncounterDecision = false;
                        return 0;
                    }
                }
            ]
        });
    },
    function onUpdateScore() {},
    function onPrepare()
    {
        local root = this.getroottable();
        local title = root.coopNativeLocalPartyId() == "party_A" ? "HOST" : "GUEST";
        this.m.Title = "Co-op battle offer (" + title + ")";
    }
});
