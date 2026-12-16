dofile("coop_contract_stream.nut");
dofile("coop_contract_negotiation_gate.nut");

local g=this.coop_contract_negotiation_gate;
local stream=this.coop_contract_stream;
local f={
    Seed="1234", Revision="2", Phase="WORLD", HostHasTownMenu=false,
    HostTown=29, OfferTown=29, Offer=3, StillOpen=true, ActiveContract=null, JobBusy=false
};
local a={ Seed="1234", Revision="2", Offer=3, Role="party_A", Agreed=true };
local b={ Seed="1234", Revision="2", Offer=3, Role="party_B", Agreed=true };

assert(g.evaluate(stream,f,a,b) == "VISIT_EMPLOYER");
f.HostHasTownMenu=true;
f.HostTown=28;
assert(g.evaluate(stream,f,a,b) == "VISIT_EMPLOYER");
f.HostTown=29;
assert(g.evaluate(stream,f,a,b) == "ALLOW_NEGOTIATION");
assert(g.evaluate(stream,f,a,a) == "BALLOT_MISMATCH");
assert(g.evaluate(stream,f,a,null) == "BALLOT_MISSING");
b.Agreed=false;
assert(g.evaluate(stream,f,a,b) == "DECLINED");
b.Agreed=true;
b.Offer=2;
assert(g.evaluate(stream,f,a,b) == "BALLOT_MISMATCH");
b.Offer=3;
b.Revision="1";
assert(g.evaluate(stream,f,a,b) == "BALLOT_MISMATCH");
b.Revision="2";
f.ActiveContract=17;
assert(g.evaluate(stream,f,a,b) == "ACTIVE_CONTRACT");
f.ActiveContract=null;
f.StillOpen=false;
assert(g.evaluate(stream,f,a,b) == "NOT_OPEN");
f.StillOpen=true;
f.Phase="BATTLE";
assert(g.evaluate(stream,f,a,b) == "HOST_BUSY");
f.Phase="WORLD";
f.JobBusy=true;
assert(g.evaluate(stream,f,a,b) == "HOST_BUSY");
print("contract negotiation gate passed: correct town, fresh distinct votes and live offer\n");
