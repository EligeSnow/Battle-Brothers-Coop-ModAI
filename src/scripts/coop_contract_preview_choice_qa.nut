// Test-only chooser: read one offer without accepting it. No vanilla option runs.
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
                    ". Choose one of the preview entries. This does not accept or change the contract. " + data.Summary;
            },
            Options = [
                {
                    Text = "Preview the first listed offer",
                    function getResult( _event )
                    {
                        local data = this.getroottable().CoopQAContractCatalogScreen;
                        data.Selected = data.Choices[0];
                        data.Closed = true;
                        return 0;
                    }
                },
                {
                    Text = "Preview the second listed offer",
                    function getResult( _event )
                    {
                        local data = this.getroottable().CoopQAContractCatalogScreen;
                        data.Selected = data.Choices[1];
                        data.Closed = true;
                        return 0;
                    }
                }
            ]
        });
    },
    function onUpdateScore() {},
    function onPrepare()
    {
        this.m.Title = "Co-op contract preview";
    }
});
