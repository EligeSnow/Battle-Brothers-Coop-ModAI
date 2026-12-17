dofile("src/scripts/coop_market_live_wire.nut");
dofile("src/scripts/coop_market_live_guest.nut");
local module=coop_market_live_guest;
function need(c,m){if(!c)throw m;}
local g=clone module;g.m=clone g.m;
local w=coop_market_live_wire, seed="300", a="party_A", b="party_B", body="MR1,4,1000,3";
local x=69, n=0, ack="0", rev=0, last=null, view=null, done=null;
local dep={placement=@() {X=x,Y=-75},canonical=@(v) v=="MR1,4,1000,3",
    send=function(doc){last=doc;return (++rev).tostring();},acked=@()ack,
    applyNative=function(v){++n;return "COMMITTED";},
    present=function(data){view=data;return true;},outcome=function(t,r){done=r;}};
need(g.setup(seed,w,dep),"setup");
need(g.query() && w.read(last,seed,b,a).Op=="QUERY","query active location");
local document={X=69,Y=-75,Revision=4,Rows=[{Seller=a,Sale=4,Count=1,Item=body}]};
need(g.receive(w.encode("VIEW",seed,a,b,document)) && n==0 && view.Rows[0].ID=="party_A:4","no automatic purchase");
need(g.requestFromUI("69,-75","party_A:4",body)=="2" && n==0,"explicit click publishes only request");
local grant={X=69,Y=-75,Request=2,Seller=a,Sale=5,Count=1,Item=body,Code="GRANTED"};
need(!g.receive(w.encode("GRANT",seed,a,b,grant)) && n==0,"wrong item/slot no mutation");
grant.Sale=4;
need(g.receive(w.encode("GRANT",seed,a,b,grant)) && n==1 &&
     !g.receive(w.encode("GRANT",seed,a,b,grant)) && n==1,"one exact native operation");
need(!g.tick() && w.read(last,seed,b,a).Value.Code=="COMMITTED" && done==null,"queue outcome, await exact ack");
ack="3";
need(g.tick() && done=="COMMITTED" && g.m.Pending==null,"finish transaction after delivery");
need(g.requestFromUI("69,-75","party_A:4",body)=="3","new click");
x=70;grant.Request=3;
need(g.receive(w.encode("GRANT",seed,a,b,grant)) && n==1,"closed or moved shop no mutation");
g.tick();need(w.read(last,seed,b,a).Value.Code=="VERIFIED_NO_WRITE","report verified no-write");
g.linkLost();need(g.m.Frozen && !g.query(),"uncertain link cannot be cleared");
print("BB_COOP_MARKET_LIVE_GUEST=PASS\n");
