// Both roles may vote on an offer; this dialog does not accept a vanilla contract.
this.coop_contract_vote_qa <- this.inherit("scripts/events/event", {
    m = {},
    function create()
    {
        this.m.ID = "event.bbcoop_contract_vote";
        this.m.IsSpecial = true;
        this.m.Screens.push({
            ID = "A", Text = "", Image = "", Banner = "", List = [], Characters = [],
            function start( _event )
            {
                local data = this.getroottable().CoopQAContractVoteDialog;
                this.Text = data.Title + " (offer " + data.Offer + "). " +
                    (data.Role == "party_A" ? "The guest wants to discuss this offer. Confirm the choice?" :
                    "Ask the host to discuss this offer?") + " This vote does not accept the contract.";
            },
            Options = [
                {
                    Text = "Confirm choice",
                    function getResult( _event )
                    {
                        this.getroottable().CoopQAContractVoteDialog.Choice = 1;
                        return 0;
                    }
                },
                {
                    Text = "Decline",
                    function getResult( _event )
                    {
                        this.getroottable().CoopQAContractVoteDialog.Choice = 0;
                        return 0;
                    }
                }
            ]
        });
    },
    function onUpdateScore() {},
    function onPrepare() { this.m.Title = "Shared contract choice"; }
});
