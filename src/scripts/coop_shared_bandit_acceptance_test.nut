dofile("src/scripts/coop_shared_bandit_acceptance.nut");
function expect(x) { if (!x) throw "acceptance assertion"; }
function fixture()
{
    local t={Coords={X=3,Y=4}}, d={
        function getTile(){return t;},
        function isAlive(){return true;},
        function getFlags(){return {function get(k){return false;}};}
    };
    local c={State="Offer", m={ActiveScreen={ID="Overview",Options=[0]}},
        function getActiveState(){return {ID=this.State};},
        function getType(){return "contract.drive_away_bandits";}
    };
    local p={m={Declined=false,LocalAccepted=false,Key="bandits"}, Bound=0,
        function stockType(c){return c != null;},
        function homeTile(c){return {Coords={X=1,Y=2}};},
        function destination(c){return d;},
        function objectiveKey(o){return o == null ? null : "bandits";},
        function stockObjective(c){return c.State=="Running" ? {} : null;},
        function matchesSession(r){return r==42;},
        function acceptLocal(r,yes,o){this.m.LocalAccepted=true; return "yes";},
        function bindLocalContract(r,w){++this.Bound; return true;}
    };
    local m={Active=null, m={LastShown=c,IsEventVisible=true}, Calls=0,
        function getActiveContract(){return this.Active;}
    };
    local a=clone coop_shared_bandit_acceptance;
    a.m=clone a.m;
    a.new <- function(path){return {function kind(d){return "R";}};};
    return {Adapter=a,Offer=c,Policy=p,Manager=m,World={Contracts=m}};
}
function original(i){++this.Calls; return 73;}
local f=fixture(), live=@() true, a=f.Adapter, m=f.Manager, c=f.Offer;
expect(!a.armLocal(42,f.World,f.Policy,c,live,false));
expect(a.dispatch(m,0,true,original)==73 && m.Calls==1 && !f.Policy.m.LocalAccepted);
expect(a.armLocal(42,f.World,f.Policy,c,live,true));
c.m.ActiveScreen.ID="Negotiation";
expect(a.dispatch(m,0,true,original)==73 && m.Calls==2 && !f.Policy.m.LocalAccepted);
c.m.ActiveScreen.ID="Overview";
expect(a.dispatch(m,0,false,original)==73 && m.Calls==3 && !f.Policy.m.LocalAccepted);
expect(a.dispatch(m,1,true,original)==73 && m.Calls==4 && !f.Policy.m.LocalAccepted);
expect(a.dispatch(m,0,true,function(i){this.Active=c; c.State="Running"; return 73;})==73);
expect(f.Policy.m.LocalAccepted && a.m.LocalChoice=="yes");
expect(!a.bindAfterPeerActivation(false) && f.Policy.Bound==0);
expect(a.bindAfterPeerActivation(true) && f.Policy.Bound==1);
expect(a.dispatch(m,0,true,original)==73 && m.Calls==5 && a.m.LocalChoice=="yes");
local g=fixture(), ga=g.Adapter, gm=g.Manager, gc=g.Offer;
expect(ga.armLocal(42,g.World,g.Policy,gc,live,true));
ga.dispatch(gm,0,true,function(i){return false;});
expect(ga.m.Candidate==null && !g.Policy.m.LocalAccepted);
print("BB_COOP_SHARED_BANDIT_ACCEPTANCE_PASS\n");

