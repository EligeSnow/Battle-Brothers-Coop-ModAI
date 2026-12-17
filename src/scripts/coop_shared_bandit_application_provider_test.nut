dofile("src/scripts/coop_shared_bandit_contract_wire_test.nut");
dofile("src/scripts/coop_shared_bandit_acceptance.nut");
dofile("src/scripts/coop_shared_bandit_application_provider.nut");
local previousFactory=getroottable()["new"];
getroottable()["new"]=function(path){
    if (path=="scripts/coop_shared_bandit_contract_wire") return clone coop_shared_bandit_contract_wire;
    return previousFactory(path);
};
local objective={Type="contract.drive_away_bandits",Kind="R",HX=123,HY=-4,TX=91,TY=-16};
function side(role,n)
{
    local r=root(role), p=policy(), a=clone coop_shared_bandit_acceptance;
    r.In <- []; r.Sent <- []; r.Ack <- "0"; r.Busy <- false;
    r.coopNativeArmApplicationLaneQA <- function(m){return m=="BB-COOP-APPLICATION-LANE-QA-1"?"READY":"REJECT";};
    r.coopNativePublishApplicationQA <- function(s){
        if (this.Busy) return "BUSY";
        need(s.find("c|")==0,"c lane");
        this.Sent.push(s.slice(2)); return "QUEUED:"+(10+this.Sent.len());
    };
    r.coopNativeTakeApplicationQA <- function(c){need(c=="c","c ingress");return this.In.len()==0?"UNAVAILABLE":this.In.remove(0);};
    r.coopNativeApplicationAckedQA <- function(c){need(c=="c","c ack");return this.Ack;};
    local w=getroottable()["new"]("scripts/coop_shared_bandit_contract_wire"), prop=w.make("911","7","113",n,objective,p);
    need(p.configure("911","7",role,objective),"configure side policy");
    p.stockObjective=function(c){return c==null?null:c.Objective;};
    local holder={Active=null,function getActiveContract(){return this.Active;}};
    local world={Contracts=holder,Assets={},Statistics={function getFlags(){return {};}}};
    a.m=clone a.m;
    local x=clone coop_shared_bandit_application_provider; x.m=clone x.m;
    need(x.open(r,prop,p,a),"provider open");
    return {Root=r,P=p,A=a,X=x,W=world,Contract={Objective=objective,function getID(){return 71;}}};
}
function activate(s)
{
    s.W.Contracts.Active=s.Contract;
    s.A.m.Policy=s.P; s.A.m.Runtime=s.Root; s.A.m.World=s.W;
    s.A.m.Frontier=@()true; s.A.m.Activated=s.Contract;
    s.A.m.LocalChoice=s.P.acceptLocal(s.Root,true,objective);
}
local h=side("party_A","59"), g=side("party_B","59"), stale=side("party_B","58");
activate(h);
h.Root.Busy=true;
need(h.X.tick()=="WAIT_QUEUE","retry queue");
h.Root.Busy=false;
need(h.X.tick()=="WAIT_PEER","host published alone");
h.Root.Ack="99";
h.Root.In.push(stale.X.document("party_B"));
h.Root.In.push(h.X.document("party_A"));
need(h.X.tick()=="WAIT_PEER" && h.X.tick()=="WAIT_PEER","ack stale / wrong role cannot ready");
g.Root.In.push(h.Root.Sent[0]);
need(g.X.tick()=="WAIT_LOCAL" && !g.P.ready() && g.Root.Sent.len()==0,"remote only does not accept");
activate(g);
need(g.X.tick()=="WAIT_DELIVERY" && !g.P.ready(),"peer READY distinct from ACK");
h.Root.In.push(g.Root.Sent[0]);
need(h.X.tick()=="WAIT_PEER_BOUND" && h.P.m.Contract==h.Contract,"host local bind without admission");
g.Root.Ack="11";
need(g.X.tick()=="WAIT_PEER_BOUND" && g.P.m.Contract==g.Contract && g.P.m.Assets!=h.P.m.Assets,"distinct guest bind and economics");
need(!g.X.mayAdmit() && g.Root.Sent.len()==2,"no peer BOUND with local READY ack");
h.Root.In.push(stale.X.document("party_B","bound"));
need(!h.X.mayAdmit(),"wrong nonce BOUND");
g.Root.In.push(h.Root.Sent[1]);
need(!g.X.mayAdmit(),"peer BOUND without local BOUND ACK");
h.Root.In.push(g.Root.Sent[1]);
need(h.X.mayAdmit() && h.Root.Sent.len()==2,"host paired BOUND");
g.Root.Ack="12";
need(g.X.mayAdmit() && g.Root.Sent.len()==2,"guest paired BOUND");
h.X.abort();
need(!h.X.mayAdmit() && h.Root.Sent.len()==3,"explicit local cancel immediately revokes");
g.Root.In.push(h.Root.Sent[2]);
need(!g.X.mayAdmit(),"authenticated post-BOUND peer cancellation");
local r=side("party_A","59");
activate(r);
need(r.X.tick()=="WAIT_PEER","replacement queued");
r.W.Contracts.Active=clone r.Contract;
r.Root.In.push(g.X.document("party_B")); r.Root.Ack="11";
need(r.X.tick()=="CLOSED" && !r.P.ready(),"same objective new stock instance cannot inherit consent");
print("BB_COOP_SHARED_BANDIT_APPLICATION_PROVIDER_PASS\n");



