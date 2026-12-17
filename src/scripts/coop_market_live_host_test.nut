dofile("src/scripts/coop_market_live_wire.nut");
dofile("src/scripts/coop_market_resale.nut");
dofile("src/scripts/coop_market_live_host.nut");
local module=coop_market_live_host;
function need(c,m){if(!c)throw m;}
local h=clone module;h.m=clone h.m;
local l=clone coop_market_resale;l.m=clone l.m;
local w=coop_market_live_wire, seed="300", a="party_A", b="party_B", body="MR1,4,1000,3";
local sent=[], reserve=0, finalize=0, ready=true, sendNow=false;
local dep={isInTown=@(role,x,y) role=="party_B" && x==69 && y==-75 && ready,
    canonical=@(m) m=="MR1,4,1000,3",
    reserveSeller=function(s,t,o,r,n){++reserve;return s>0;},
    finalizeSeller=function(s,r,n,d){++finalize;return true;},
    send=function(doc){if(!sendNow)return false;sent.push(doc);return true;}};
need(h.setup(seed,w,l,dep),"initialize");
need(h.localSale("69,-75",4,body)=="party_A:4","observed native seller registers");
local query=w.encode("QUERY",seed,b,a,{X=69,Y=-75,Request=1,Revision=0});
need(h.receive(query) && !h.flush(),"transport back-pressure retains response");
sendNow=true;
need(h.flush() && !h.receive(query) && w.read(sent[0],seed,a,b).Value.Rows.len()==1,"reply and reject replay");
local v={X=69,Y=-75,Request=2,Seller=a,Sale=4,Count=1,Item=body};
need(h.receive(w.encode("BUY",seed,b,a,v)) && reserve==1 && l.view(seed,"69,-75").Rows.len()==0,"single reservation");
local result=clone v;result.Code <- "COMMITTED";
need(!h.receive(w.encode("RESULT",seed,b,a,result)) && finalize==0,"cannot settle before grant is sent");
need(h.flush() && w.read(sent[1],seed,a,b).Value.Code=="GRANTED","send grant");
result.Sale=5;
need(!h.receive(w.encode("RESULT",seed,b,a,result)) && finalize==0,"scope receipt");
result.Sale=4;
need(h.receive(w.encode("RESULT",seed,b,a,result)) && finalize==1 &&
     !h.receive(w.encode("RESULT",seed,b,a,result)) && l.view(seed,"69,-75").Rows.len()==0,"settle once");
need(h.localSale("69,-75",5,body)=="party_A:5","new listing");
v.Sale=5;v.Request=3;
need(h.receive(w.encode("BUY",seed,b,a,v)) && h.flush(),"new grant");
h.linkLost();
need(h.m.Frozen && !h.receive(query) && l.view(seed,"69,-75").Rows.len()==0,"loss freezes the pending reservation");
local other=clone module;other.m=clone other.m;
local otherLedger=clone coop_market_resale;otherLedger.m=clone otherLedger.m;
dep.isInTown=@(r,x,y) x==69 && y==-75;
local written=0;
dep.applyNative <- function(value){++written;return "COMMITTED";};
need(other.setup(seed,w,otherLedger,dep),"initialize reverse host");
local saleDoc=w.encode("SALE",seed,b,a,{X=69,Y=-75,Sale=41,Count=1,Item=body});
need(other.receive(saleDoc) && other.localRows("69,-75").Rows[0].ID=="party_B:41","guest listing enters host shop");
need(other.localBuyFromUI("69,-75","party_B:42",body)==null && written==0,"invalid item click never writes");
local award=other.localBuyFromUI("69,-75","party_B:41",body);
need(award.Outcome=="COMMITTED" && written==1 && other.flush(),"host callback once");
need(w.read(sent[sent.len()-1],seed,a,b).Op=="DISPOSITION" && other.localRows("69,-75").Rows.len()==0,"report host checkout to seller");
need(other.localBuyFromUI("69,-75","party_B:41",body)==null && written==1,"cannot rebuy guest item");
print("BB_COOP_MARKET_LIVE_HOST=PASS\n");
