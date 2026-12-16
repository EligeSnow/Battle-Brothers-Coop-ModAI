// Read-only detail view populated from the validated host contract response.
this.coop_contract_preview_detail_qa <- this.inherit("scripts/events/event", {
    m = {},
    function create()
    {
        this.m.ID = "event.bbcoop_contract_preview_detail";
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
                local data = this.getroottable().CoopQAContractDetail;
                this.Text = data.Name + " (offer " + data.ID + ", faction " + data.Faction +
                    "). This is a read-only preview. No contract is accepted.";
            },
            Options = [
                {
                    Text = "Close",
                    function getResult( _event )
                    {
                        this.getroottable().CoopQAContractDetail.Closed = true;
                        return 0;
                    }
                }
            ]
        });
    },
    function onUpdateScore() {},
    function onPrepare()
    {
        this.m.Title = "Contract details from the host";
    }
});
