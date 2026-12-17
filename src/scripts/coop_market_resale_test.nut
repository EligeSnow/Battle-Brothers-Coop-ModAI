dofile("coop_market_resale.nut");
local b=clone coop_market_resale; b.m=clone b.m;
function check(v, why) { if(!v) throw why; }
check(b.arm("9241"),"arm");
check(b.recordSale("9241","party_A",1,77,"spear_7375")=="party_A:1","list A");
check(b.recordSale("9241","party_A",1,77,"spear_7375")=="party_A:1","retry sale");
check(b.recordSale("9241","party_A",1,77,"spear_9000")==null,"reject altered sale");
check(b.recordSale("9241","party_B",1,89,"spear_7375")=="party_B:1","list B");
check(b.view("9241",77).Rows.len()==1 && b.view("9241",89).Rows.len()==1,"town scope");
check(b.view("9241",77).Rows[0].Body=="spear_7375","exact sold metadata");
check(b.buy("9241","party_B",1,89,"party_A:1","spear_7375")=="UNAVAILABLE","wrong town");
check(b.buy("9241","party_B",2,77,"party_A:1","spear_9000")=="UNAVAILABLE","wrong item");
check(b.buy("9241","party_B",3,77,"party_A:1","spear_7375")=="GRANTED","B reserves A's sale");
check(b.buy("9241","party_A",1,77,"party_A:1","spear_7375")=="UNAVAILABLE","first reservation wins");
check(b.view("9241",77).Rows.len()==0 && !b.settle("9241","party_B",3,"UNKNOWN"),"uncertain write never relists");
check(b.settle("9241","party_B",3,"VERIFIED_NO_WRITE") && b.view("9241",77).Rows.len()==1,"no-write relists");
check(b.buy("9241","party_B",3,77,"party_A:1","spear_7375")=="VERIFIED_NO_WRITE","retry receives terminal receipt");
check(!b.settle("9241","party_B",3,"COMMITTED"),"cannot change final receipt");
check(b.buy("9241","party_B",4,77,"party_A:1","spear_7375")=="GRANTED" &&
    b.settle("9241","party_B",4,"COMMITTED") && b.settle("9241","party_B",4,"COMMITTED"),"confirm once");
check(b.view("9241",77).Rows.len()==0 && b.buy("9241","party_B",5,77,"party_A:1","spear_7375")=="UNAVAILABLE","cannot rebuy");
check(b.buy("9241","party_A",2,89,"party_B:1","spear_7375")=="GRANTED" &&
    b.settle("9241","party_A",2,"COMMITTED"),"reverse direction, same fingerprint different original");
print("BB_COOP_MARKET_RESALE_POLICY=PASS\n");
