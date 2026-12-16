// Exact-build sq.exe test. There is deliberately no World or contract object.
dofile("coop_contract_stream.nut");
dofile("coop_contract_arbiter.nut");
local stream = this.coop_contract_stream;
local arbiter = this.coop_contract_arbiter;

local function makeSet( _ids, _revision )
{
    local offers = [];
    foreach (id in _ids)
    {
        local offer = { Hash = id + 100, ID = id,
            Type = "contract.test_offer", Faction = 2, Items = [] };
        local wire = stream.encodeOffer(offer);
        assert(wire != null);
        offers.push({ ID = id, Hash = offer.Hash, Type = offer.Type,
            Bytes = wire.len(), Wire = wire });
    }
    return stream.encodeAll({ Total = offers.len(), Captured = offers.len(),
        Failures = [], Offers = offers }, "1234", _revision);
}

assert(!arbiter.configure("1234", "party_A", "party_A", stream));
assert(arbiter.configure("1234", "party_A", "party_B", stream));
assert(arbiter.configure("1234", "party_A", "party_B", stream));
assert(!arbiter.configure("4321", "party_A", "party_B", stream));
local a = { Campaign = "1234", Company = "party_A", HostOfferID = 11,
    Revision = "1", Option = 0, Nonce = "1" };
local b = { Campaign = "1234", Company = "party_B", HostOfferID = 11,
    Revision = "1", Option = 0, Nonce = "1" };
assert(arbiter.begin(a).Status == "NO_SNAPSHOT");
local set1 = makeSet([19, 11], "1");
assert(set1 != null && arbiter.loadSet(set1));
assert(arbiter.loadSet(set1) && arbiter.getRevision() == "1");

local granted = arbiter.begin(a);
assert(granted.Status == "GRANTED" && granted.Ticket == "party_A:1");
assert(arbiter.begin(a).Ticket == granted.Ticket);
assert(arbiter.begin(b).Status == "BUSY");
assert(!arbiter.loadSet(makeSet([11, 19], "2")));
local wrongNonce = clone a;
wrongNonce.Option = 1;
assert(arbiter.begin(wrongNonce).Status == "NONCE_CONFLICT");
assert(arbiter.finish(granted.Ticket, "KEEP_OPEN").Status == "COMMITTED");
assert(arbiter.finish(granted.Ticket, "KEEP_OPEN").Status == "COMMITTED");
assert(arbiter.finish(granted.Ticket, "ACCEPTED").Status == "OUTCOME_CONFLICT");
assert(arbiter.begin(a).Outcome == "KEEP_OPEN");
assert(arbiter.needsSnapshot() && arbiter.begin(b).Status == "NEEDS_SNAPSHOT");
assert(!arbiter.loadSet(set1));
assert(arbiter.loadSet(makeSet([11, 19], "2")));

a.Revision = "2";
a.Option = 1;
a.Nonce = "2";
granted = arbiter.begin(a);
assert(granted.Status == "GRANTED");
assert(arbiter.finish(granted.Ticket, "ACCEPTED").Status == "COMMITTED");
assert(arbiter.getActive("party_A") == 11);
assert(arbiter.getActive("party_B") == null);
assert(!arbiter.loadSet(makeSet([11, 19], "3"))); // claimed ID reappears
assert(arbiter.needsSnapshot());
assert(arbiter.loadSet(makeSet([19], "3")));

a.HostOfferID = 19;
a.Revision = "3";
a.Nonce = "3";
assert(arbiter.begin(a).Status == "COMPANY_ACTIVE");
b.Revision = "3";
b.Nonce = "2";
assert(arbiter.begin(b).Status == "ALREADY_CLAIMED");
b.HostOfferID = 19;
b.Nonce = "3";
granted = arbiter.begin(b);
assert(granted.Status == "GRANTED");
assert(arbiter.finish(granted.Ticket, "ACCEPTED").Status == "COMMITTED");
assert(arbiter.getActive("party_A") == 11 &&
    arbiter.getActive("party_B") == 19);
assert(arbiter.loadSet(makeSet([], "4")));
assert(arbiter.begin(b).Status == "COMMITTED");

local wrongCampaign = clone a;
wrongCampaign.Campaign = "4321";
wrongCampaign.Revision = "4";
wrongCampaign.Nonce = "4";
assert(arbiter.begin(wrongCampaign).Status == "WRONG_CAMPAIGN");
local stale = clone a;
stale.Revision = "2";
stale.Nonce = "5";
assert(arbiter.begin(stale).Status == "STALE_REVISION");
assert(arbiter.begin(stale).Status == "STALE_REVISION");
assert(arbiter.finish("party_A:5", "ACCEPTED").Status == "INVALID");
assert(arbiter.begin({}).Status == "INVALID");
assert(arbiter.getActive("unknown") == null);

// Removal does not occupy a company's active slot or let the old ID return.
dofile("coop_contract_arbiter.nut");
local removal = this.coop_contract_arbiter;
assert(removal.configure("1234", "party_A", "party_B", stream));
assert(removal.loadSet(makeSet([37], "1")));
local decline = { Campaign = "1234", Company = "party_B",
    HostOfferID = 37, Revision = "1", Option = 0, Nonce = "1" };
local declineResult = removal.begin(decline);
assert(declineResult.Status == "GRANTED");
assert(removal.finish(declineResult.Ticket, "REMOVED").Status == "COMMITTED");
assert(removal.getActive("party_B") == null);
assert(!removal.loadSet(makeSet([37], "2")));
assert(removal.loadSet(makeSet([38], "2")));
decline.HostOfferID = 38;
decline.Revision = "2";
decline.Nonce = "2";
assert(removal.begin(decline).Status == "GRANTED");
print("pure contract choice arbitration checks passed\n");
