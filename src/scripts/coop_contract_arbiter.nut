// Pure host-side contract choice arbiter. This is a decision journal only:
// no World, vanilla contract, option getResult, RNG or network calls.
this.coop_contract_arbiter <- {
    m = {
        Campaign = null,
        PartyA = null,
        PartyB = null,
        Stream = null,
        SetText = null,
        Revision = "0",
        Open = {},
        Claimed = {},
        Active = {},
        Nonces = {},
        NonceCount = 0,
        PendingTicket = null,
        NeedsSnapshot = false
    },

    function validCompany( _value )
    {
        if (typeof _value != "string" || _value.len() == 0 ||
            _value.len() > 32) return false;
        for (local i = 0; i < _value.len(); i = ++i)
        {
            local c = _value[i];
            if (!((c >= 65 && c <= 90) || (c >= 97 && c <= 122) ||
                (c >= 48 && c <= 57) || c == 95)) return false;
        }
        return true;
    },

    function configure( _campaign, _partyA, _partyB, _stream )
    {
        if (typeof _campaign == "integer") _campaign = "" + _campaign;
        if (_stream == null || !_stream.validU64(_campaign) ||
            !this.validCompany(_partyA) || !this.validCompany(_partyB) ||
            _partyA == _partyB) return false;
        if (this.m.Campaign != null)
            return this.m.Campaign == _campaign &&
                this.m.PartyA == _partyA && this.m.PartyB == _partyB &&
                this.m.Stream == _stream;
        this.m.Campaign = _campaign;
        this.m.PartyA = _partyA;
        this.m.PartyB = _partyB;
        this.m.Stream = _stream;
        this.m.Active[_partyA] <- null;
        this.m.Active[_partyB] <- null;
        return true;
    },

    function loadSet( _text )
    {
        if (this.m.Campaign == null || this.m.PendingTicket != null)
            return false;
        local parsed = this.m.Stream.decodeAll(_text, this.m.Campaign);
        if (parsed == null) return false;
        local order = this.m.Stream.compareDecimal(parsed.Revision,
            this.m.Revision);
        if (order < 0 || (order == 0 &&
            (this.m.NeedsSnapshot || _text != this.m.SetText))) return false;
        if (order == 0) return true;
        local replacement = {};
        foreach (entry in parsed.Offers)
        {
            local key = "host:" + entry.ID;
            if (key in this.m.Claimed || key in replacement) return false;
            replacement[key] <- true;
        }
        this.m.Open = replacement;
        this.m.Revision = parsed.Revision;
        this.m.SetText = _text;
        this.m.NeedsSnapshot = false;
        return true;
    },

    function validRequest( _request )
    {
        if (typeof _request != "table") return false;
        foreach (name in ["Campaign", "Company", "HostOfferID",
                          "Revision", "Option", "Nonce"])
            if (!(name in _request)) return false;
        return this.m.Stream.validU64(_request.Campaign) &&
            (_request.Company == this.m.PartyA ||
             _request.Company == this.m.PartyB) &&
            typeof _request.HostOfferID == "integer" &&
            _request.HostOfferID > 0 &&
            _request.HostOfferID <= 2147483647 &&
            this.m.Stream.validU64(_request.Revision) &&
            typeof _request.Option == "integer" &&
            _request.Option >= 0 && _request.Option <= 255 &&
            this.m.Stream.validU64(_request.Nonce);
    },

    function response( _status, _ticket = null, _outcome = null )
    {
        return { Status = _status, Ticket = _ticket, Outcome = _outcome };
    },

    function begin( _request )
    {
        if (this.m.Campaign == null || !this.validRequest(_request))
            return this.response("INVALID");
        local ticket = _request.Company + ":" + _request.Nonce;
        local fingerprint = _request.Campaign + ":" +
            _request.Company + ":" + _request.HostOfferID + ":" +
            _request.Revision + ":" + _request.Option + ":" +
            _request.Nonce;
        if (ticket in this.m.Nonces)
        {
            local previous = this.m.Nonces[ticket];
            if (previous.Fingerprint != fingerprint)
                return this.response("NONCE_CONFLICT");
            return this.response(previous.Status, ticket, previous.Outcome);
        }
        if (this.m.SetText == null) return this.response("NO_SNAPSHOT");
        if (this.m.PendingTicket != null) return this.response("BUSY");
        if (this.m.NeedsSnapshot) return this.response("NEEDS_SNAPSHOT");
        if (this.m.NonceCount >= 4096) return this.response("JOURNAL_FULL");

        local status = "GRANTED";
        local key = "host:" + _request.HostOfferID;
        if (_request.Campaign != this.m.Campaign)
            status = "WRONG_CAMPAIGN";
        else if (_request.Revision != this.m.Revision)
            status = "STALE_REVISION";
        else if (key in this.m.Claimed)
            status = "ALREADY_CLAIMED";
        else if (!(key in this.m.Open))
            status = "NOT_OPEN";
        else if (this.m.Active[_request.Company] != null)
            status = "COMPANY_ACTIVE";

        this.m.Nonces[ticket] <- {
            Fingerprint = fingerprint,
            Status = status,
            Outcome = null,
            Company = _request.Company,
            HostOfferID = _request.HostOfferID
        };
        this.m.NonceCount++;
        if (status == "GRANTED") this.m.PendingTicket = ticket;
        return this.response(status, ticket);
    },

    function finish( _ticket, _outcome )
    {
        if (typeof _ticket != "string" ||
            (_outcome != "KEEP_OPEN" && _outcome != "ACCEPTED" &&
             _outcome != "REMOVED") || !(_ticket in this.m.Nonces))
            return this.response("INVALID");
        local record = this.m.Nonces[_ticket];
        if (record.Status == "COMMITTED")
            return record.Outcome == _outcome ?
                this.response("COMMITTED", _ticket, _outcome) :
                this.response("OUTCOME_CONFLICT");
        if (record.Status != "GRANTED" ||
            this.m.PendingTicket != _ticket)
            return this.response("INVALID");
        if (_outcome == "ACCEPTED" || _outcome == "REMOVED")
        {
            local key = "host:" + record.HostOfferID;
            this.m.Claimed[key] <- record.Company;
            if (key in this.m.Open) delete this.m.Open[key];
            if (_outcome == "ACCEPTED")
                this.m.Active[record.Company] = record.HostOfferID;
        }
        record.Status = "COMMITTED";
        record.Outcome = _outcome;
        this.m.PendingTicket = null;
        this.m.NeedsSnapshot = true;
        return this.response("COMMITTED", _ticket, _outcome);
    },

    function getActive( _company )
    {
        if (_company != this.m.PartyA && _company != this.m.PartyB)
            return null;
        return this.m.Active[_company];
    },

    function getRevision() { return this.m.Revision; },
    function needsSnapshot() { return this.m.NeedsSnapshot; }
};
