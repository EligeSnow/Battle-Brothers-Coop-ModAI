// Read-only gate for a future vanilla negotiation callback. No World or UI calls.
// The adapter must supply stamped observations from the current host update.
this.coop_contract_negotiation_gate <- {
    function positiveId( _n )
    {
        return typeof _n == "integer" && _n > 0 && _n <= 2147483647;
    },

    function evaluate( _stream, _frontier, _host, _guest )
    {
        if (_stream == null || typeof _frontier != "table") return "INVALID";
        foreach (key in ["Seed","Revision","Phase","HostHasTownMenu","HostTown","OfferTown",
                         "Offer","StillOpen","ActiveContract","JobBusy"])
            if (!(key in _frontier)) return "INVALID";
        if (!_stream.validU64(_frontier.Seed) || _frontier.Seed == "0" ||
            !_stream.validU64(_frontier.Revision) || _frontier.Revision == "0" ||
            !this.positiveId(_frontier.Offer) || !this.positiveId(_frontier.OfferTown))
            return "INVALID";

        if (_frontier.Phase != "WORLD" || _frontier.JobBusy != false)
            return "HOST_BUSY";
        if (_frontier.ActiveContract != null) return "ACTIVE_CONTRACT";
        if (_frontier.StillOpen != true) return "NOT_OPEN";

        foreach (index, ballot in [_host,_guest])
        {
            if (typeof ballot != "table") return "BALLOT_MISSING";
            foreach (key in ["Seed","Revision","Offer","Role","Agreed"])
                if (!(key in ballot)) return "BALLOT_MISSING";
            if (ballot.Role != (index == 0 ? "party_A" : "party_B") ||
                ballot.Seed != _frontier.Seed || ballot.Revision != _frontier.Revision ||
                ballot.Offer != _frontier.Offer) return "BALLOT_MISMATCH";
            if (ballot.Agreed != true) return "DECLINED";
        }

        // getCurrentTown() can still hold the last visited town after leaving.
        // An open, settled town menu is required separately for the next UI step.
        if (_frontier.HostHasTownMenu != true ||
            !this.positiveId(_frontier.HostTown) || _frontier.HostTown != _frontier.OfferTown)
            return "VISIT_EMPLOYER";
        return "ALLOW_NEGOTIATION";
    }
};
