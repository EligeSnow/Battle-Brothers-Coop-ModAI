dofile("src/scripts/coop_market_live_wire.nut");
dofile("src/scripts/coop_market_resale.nut");
dofile("src/scripts/coop_market_ledger_storage.nut");
local w=coop_market_live_wire,s=coop_market_ledger_storage;
function fresh(){local n=clone coop_market_resale;n.m=clone n.m;return n;}
function need(v,m){if(!v)throw m;}
local seed="300", a="party_A", b="party_B", body="MR1,4,1000,3",t="69,-75",src=fresh();
need(src.arm(seed) && src.recordSale(seed,a,3,t,body)=="party_A:3" &&
    src.recordSale(seed,b,5,t,body)=="party_B:5","open listings");
need(src.buy(seed,b,17,t,"party_A:3",body)=="GRANTED","open reservation");
local rec=s.encode(src.checkpoint(seed),w,src),cold=fresh(),v=s.parse(seed,rec,w,cold);
need(rec!=null && v!=null && cold.restoreCheckpoint(seed,v,@(x)x=="MR1,4,1000,3"),"round-trip");
need(cold.view(seed,t).Rows.len()==1 && cold.view(seed,t).Rows[0].ID=="party_B:5","only unbought item visible");
need(s.parse("301",rec,w,cold)==null && s.parse(seed,rec+";",w,cold)==null,"no other session or extra row");
need(s.parse(seed,"MLC1;300;0;0;0;1;party_A:1|001,-9|MR1,4,0,3|L|-|0",w,cold)==null,"wrong town grammar");
need(s.parse(seed,"MLC1;300;0;0;0;1;party_A:1|1,-9|MR1,4,0,3|L|-|00",w,cold)==null,"noncanonical number");
print("BB_COOP_MARKET_LEDGER_STORAGE=PASS\n");
