dofile("src/scripts/coop_live_application_mux.nut");
local module=coop_live_application_mux;
function need(v,m){if(!v)throw m;}
function root(role)
{
    return {Role=role, Link="CONNECTING", Seed="803", Incoming=[], Read=0, Armed=0, Last="",
        coopNativeLocalPartyId=function(){return this.Role;},coopNativeSessionSeed=function(){return this.Seed;},
        coopNativePeerLink=function(){return this.Link;},
        coopNativeArmApplicationLane=function(m){if(m!="BB-COOP-APPLICATION-LANE-1")return "REJECT";++this.Armed;return "READY";},
        coopNativePublishApplication=function(p){this.Last=p;return "QUEUED:5";},
        coopNativeTakeApplication=function(c){++this.Read;return this.Incoming.len()>0 ? this.Incoming.remove(0):"UNAVAILABLE";},
        coopNativeApplicationAcked=@(c) "5"};
}
function mux(r){local a=clone module;a.m=clone a.m;need(a.configure(r),"set");return a;}
local g=root("party_B"),h=root("party_A"),b=mux(g),a=mux(h);
need(!b.ready() && g.Armed==0,"wait for live transport");
g.Link="LIVE";h.Link="LIVE";
need(a.publish("invitation","O1;A=1")=="5" && h.Last=="c|I|O1;A=1","host advertises");
need(b.publish("invitation","forged")==null,"guest cannot publish invite");
g.Incoming=["I|O1;A=1","A|CAB1;ready=1"];
need(b.take("activation")=="UNAVAILABLE" && g.Read==1,"invitation quarantined to logical inbox");
need(b.take("activation")=="UNAVAILABLE" && g.Read==1,"no swallowing order");
need(b.take("invitation")=="O1;A=1" && b.take("activation")=="CAB1;ready=1","both owners receive");
need(b.acked("activation")=="5" && g.Armed==1,"ACK documented as transport only");
need(b.publish("m","sale")=="5" && g.Last=="m|sale","market separate");
g.Link="LOST";
need(!b.ready() && b.take("activation")=="UNAVAILABLE","lost link freezes");
g.Link="LIVE";
need(!b.ready(),"do not reopen uncertain generation");
h.Incoming=["I|invalid"];
need(a.take("invitation")=="UNAVAILABLE" && a.m.Frozen,"wrong direction inbound");
print("BB_COOP_LIVE_APPLICATION_MUX=PASS\n");
