dofile("src/scripts/coop_trophy_live_agreement.nut");
local module=coop_trophy_live_agreement;
function need(c,m){if(!c)throw m;}
function f(role)
{
    local m=clone module;m.m=clone m.m;
    local mux={Up=true,In=[],Out=[],Seq=0,Ack="0",
        ready=function(){return this.Up;},acked=function(ch){return this.Ack;},
        publish=function(ch,text){this.Out.push(text);return (++this.Seq).tostring();},
        take=function(ch){return this.In.len()==0 ? "UNAVAILABLE":this.In.remove(0);}};
    return {M=m,X=mux,S={Role=role,Seed="1",Battle="2",Site="3",Victory="v"},
        R={coopNativeLocalPartyId=@()role,coopNativeSessionSeed=@() "1"}};
}
local a=f("party_A"),b=f("party_B"),body="ITL1;exact";
local validate=@(scope,doc) scope.Seed=="1" && doc=="ITL1;exact";
need(a.M.configure(a.R,a.X,a.S,body,validate) && b.M.configure(b.R,b.X,b.S,null,validate),"role setup");
need(a.M.tick(a.S)=="WAIT_ECHO" && b.M.tick(b.S)=="WAIT_OFFER","await actual offer");
a.X.Ack="1";need(a.M.tick(a.S)=="WAIT_ECHO","delivery without echo insufficient");
b.X.In.push(a.X.Out[0]);
need(b.M.tick(b.S)=="WAIT_COMMIT","echo exactly validated body");
a.X.In.push(b.X.Out[0]);
need(a.M.tick(a.S)=="WAIT_DELIVERY","send commit after exact echo");
b.X.Ack="1";b.X.In.push(a.X.Out[1]);
need(b.M.tick(b.S)=="READY" && a.M.tick(a.S)=="WAIT_DELIVERY","both contexts after commit delivery");
a.X.Ack="2";need(a.M.tick(a.S)=="READY","same agreement");
a.X.Up=false;need(a.M.tick(a.S)=="FROZEN","closed loss");
local invalid=f("party_B");
need(invalid.M.configure(invalid.R,invalid.X,invalid.S,null,validate),"configure invalid path");
invalid.X.In.push("ITL1;other");
need(invalid.M.tick(invalid.S)=="FROZEN","different stock refused");
print("BB_COOP_TROPHY_AGREEMENT=PASS\n");
