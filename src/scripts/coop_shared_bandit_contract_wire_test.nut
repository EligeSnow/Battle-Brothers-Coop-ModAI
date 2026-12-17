// Tests the existing native QV1 wire shape without opening a game or network socket.
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_world_sync.nut");
dofile("src/scripts/coop_shared_bandit_contract.nut");
dofile("src/scripts/coop_shared_bandit_contract_wire.nut");
function new(path)
{
    if (path == "scripts/coop_encounter_snapshot") return clone coop_encounter_snapshot;
    if (path == "scripts/coop_world_sync") return clone coop_world_sync;
    throw "unexpected test script "+path;
}
function need(ok,msg){if (!ok) throw msg;}
function policy()
{
    local p=clone coop_shared_bandit_contract; p.m=clone p.m; return p;
}
function root(role)
{
    return {Role=role,Phase="WORLD",Link="LIVE",View="E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A",
        function coopNativeSessionSeed(){return "911";}, function coopNativeEncounterSnapshot(){return this.View;},
        function coopNativeLocalPartyId(){return this.Role;},function coopNativeWorldPhase(){return this.Phase;},
        function coopNativePeerLink(){return this.Link;}};
}
local a=root("party_A"),b=root("party_B"),pa=policy(),pb=policy(),wire=clone coop_shared_bandit_contract_wire;
local o={Type="contract.drive_away_bandits",Kind="R",HX=123,HY=-4,TX=91,TY=-16};
local p=wire.make("911","7","113","59",o,pa);
need(pa.configure(p.Seed,p.Offer,"party_A",p.Objective),"host configure");
local offer=wire.hostOffer(a,p,pa);
need(offer != null && wire.readHostOffer(b,offer+";garbage=1",pb)==null,"strict offer");
need(wire.readHostOffer(a,offer,pa)==null,"offer only on guest");
local inbound=wire.readHostOffer(b,offer,pb);
need(inbound != null && inbound.Key==p.Key && !pb.ready() && !pa.ready(),"proposal alone is not consent");
need(pb.configure(inbound.Seed,inbound.Offer,"party_B",inbound.Objective),"guest configure");
local mismatch=clone o; mismatch.TY=-17;
need(wire.guestChoice(b,inbound,pb,true,mismatch)==null,"locally matched exact objective required");
need(wire.guestChoice(b,inbound,pb,"yes",o)==null,"explicit local boolean");
local bogus=wire.decisionText(p,true);
need(!wire.guestReadDecision(b,inbound,pb,bogus),"host cannot vote on behalf of guest");
local vote=wire.guestChoice(b,inbound,pb,true,o);
need(vote=="QV1;seed=911;rev=113;offer=7;nonce=59;vote=1","native-supported authenticated QV1 shape");
need(!wire.hostReadChoice(a,p,pa,"QV1;seed=911;rev=113;offer=7;nonce=58;vote=1"),"stale nonce rejected");
need(!wire.hostReadChoice(a,p,pa,"QV1;seed=911;rev=112;offer=7;nonce=59;vote=1"),"stale revision rejected");
a.Phase="BATTLE";
need(!wire.hostReadChoice(a,p,pa,vote),"votes world phase only");
a.Phase="WORLD";
local emptyView=a.View;
a.View="E1;seq=2;A=91,1931,0,0,A;B=0,0,0,0,A";
need(!wire.hostReadChoice(a,p,pa,vote),"scoped active fight can retain WORLD legacy phase");
a.View=emptyView;
need(wire.hostReadChoice(a,p,pa,vote) && !pa.ready() && wire.hostDecision(a,p,pa)==null,"guest vote alone no activation");
need(pa.acceptLocal(a,true,o)!=null && pa.ready(),"explicit host vote");
local decision=wire.hostDecision(a,p,pa);
need(decision != null && !wire.guestReadDecision(b,inbound,pb,decision+";suffix=x"),"strict host decision");
need(wire.guestReadDecision(b,inbound,pb,decision) && pb.ready(),"authenticated exact two-party decision");
local dc=policy(), dh=policy();
local denied=wire.make("911","8","114","60",o,dh);
need(dh.configure("911","8","party_A",o) && dc.configure("911","8","party_B",o),"reject fixture");
local no=wire.guestChoice(b,denied,dc,false,o);
need(no=="QV1;seed=911;rev=114;offer=8;nonce=60;vote=0" &&
    wire.hostReadChoice(a,denied,dh,no) && !dh.ready() &&
    wire.guestReadDecision(b,denied,dc,wire.hostDecision(a,denied,dh)) && !dc.ready(),
    "decline stops admission without touching personal stock contracts");
print("BB_COOP_SHARED_BANDIT_NATIVE_VOTE_CODEC_PASS\n");
