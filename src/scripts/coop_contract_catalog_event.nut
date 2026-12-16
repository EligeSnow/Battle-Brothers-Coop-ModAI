// Read-only view for the isolated guest QA. It never accepts a contract.
this.coop_contract_catalog_event <- this.inherit("scripts/events/event", {
    m = {},
    function create()
    {
        this.m.ID = "event.bbcoop_contract_catalog";
        this.m.IsSpecial = true;
        this.m.Screens.push({
            ID = "A",
            Text = "",
            Image = "",
            Banner = "",
            List = [],
            Characters = [],
            function start( _event )
            {
                local root = this.getroottable();
                local data = root.CoopQAContractCatalogScreen;
                this.Text = "Open offers from the host: " + data.Count +
                    ". This list is read-only. You cannot accept a contract here. " + data.Summary;
            },
            Options = [
                {
                    Text = "Close",
                    function getResult( _event )
                    {
                        local root = this.getroottable();
                        if ("CoopQAContractCatalogScreen" in root)
                            root.CoopQAContractCatalogScreen.Closed = true;
                        return 0;
                    }
                }
            ]
        });
    },
    function onUpdateScore() {},
    function onPrepare()
    {
        this.m.Title = "Co-op contract offers";
    }
});
