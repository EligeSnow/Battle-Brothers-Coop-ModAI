dofile("src/scripts/coop_market_resale.nut");
local module=coop_market_resale;
function fresh(){local n=clone module;n.m=clone n.m;return n;}
function need(v,m){if(!v)throw m;}
local seed="9021",a="party_A",b="party_B",x="MR1,4,1000,3",n=fresh();
need(n.stableTown("69,-75") && !n.stableTown("69,-075") && !n.stableTown("69,-0") &&
    !n.stableTown("69,-75,0") && !n.stableTown(69),"stable canonical town tile");
local valid=@(body) body=="MR1,4,1000,3";
need(n.arm(seed),"arm");
need(n.recordSale(seed,a,12,"69,-75",x)=="party_A:12","sale listed");
need(n.recordSale(seed,a,13,"69,-75",x)=="party_A:13","distinct identical objects");
need(n.recordSale(seed,b,28,"70,-75",x)=="party_B:28","second seller");
need(n.buy(seed,b,9,"69,-75","party_A:12",x)=="GRANTED","open reservation");
need(n.buy(seed,a,8,"70,-75","party_B:28",x)=="GRANTED" &&
    n.settle(seed,a,8,"COMMITTED"),"closed sale");
local state=n.checkpoint(seed),bad=clone state;
need(state!=null,"export");
bad.Rows=clone state.Rows; bad.Rows[0]=clone bad.Rows[0];bad.Rows[0].Body="arbitrary_item";
local cold=fresh();
need(!cold.restoreCheckpoint(seed,bad,valid) && cold.m.Session==null,"refuse malformed atomically");
need(!cold.restoreCheckpoint("9022",state,valid),"wrong session");
need(cold.restoreCheckpoint(seed,state,valid),"cold restore");
need(cold.view(seed,"69,-75").Rows.len()==1 && cold.view(seed,"69,-75").Rows[0].ID=="party_A:13",
     "unbought stock stays visible; uncertain stock is held");
need(cold.view(seed,"70,-75").Rows.len()==0 && cold.recordSale(seed,b,28,"70,-75",x)=="party_B:28" &&
     cold.view(seed,"70,-75").Rows.len()==0,"sold entry persists but does not relist");
need(cold.buy(seed,b,9,"69,-75","party_A:12",x)==null && !cold.settle(seed,b,9,"COMMITTED"),
     "stale reservation cannot be applied or converted");
need(cold.buy(seed,b,10,"69,-75","party_A:12",x)=="UNAVAILABLE" &&
     cold.buy(seed,b,11,"69,-75","party_A:13",x)=="GRANTED","only new unreserved item can be bought");
local repeated=fresh();
need(repeated.restoreCheckpoint(seed,cold.checkpoint(seed),valid) && repeated.view(seed,"69,-75").Rows.len()==0,
     "repeated restart does not resurrect held reservations");
print("BB_COOP_MARKET_LEDGER_CHECKPOINT_QA=PASS\n");
