dofile("src/scripts/coop_market_live_wire.nut");
local w=coop_market_live_wire,a="party_A",b="party_B",seed="18446744073709551615";
function check(ok,msg){if(!ok)throw msg;}
function round(op,from,to,v)
{
    local t=w.encode(op,seed,from,to,v), r=w.read(t,seed,from,to);
    check(t!=null && r!=null && r.Op==op && r.Value.X==v.X && r.Value.Y==v.Y,op);
    check(w.read(t,seed,to,from)==null && w.read(t,"1",from,to)==null,op+" direction/seed");
    check(w.read(t+";x",seed,from,to)==null,op+" trailing");
    return t;
}
local sale={X=-999999,Y=123,Sale=8,Count=1,Item="MR1,4,1000,3"};
local s=round("SALE",b,a,sale);
check(w.item(sale.Item).Ammo==3,"typed payload");
local view={X=-999999,Y=123,Revision=8,Rows=[
    {Seller=a,Sale=7,Count=1,Item="MR1,1,7375,-1"},
    {Seller=a,Sale=9,Count=1,Item="MR1,5,17250,-1"},
    {Seller=b,Sale=3,Count=1,Item="MR1,4,1000,3"}]};
local vv=round("VIEW",a,b,view);
check(w.read(vv,seed,a,b).Value.Rows.len()==3 && w.read(vv,seed,a,b).Value.Rows[2].Count==1,"view size and quantity");
round("VIEW",a,b,{X=0,Y=0,Revision=0,Rows=[]});
local deal={X=-999999,Y=123,Request=2147483647,Seller=a,Sale=7,Count=1,Item="MR1,1,7375,-1"};
round("BUY",b,a,deal);
deal.Code <- "GRANTED";
round("GRANT",a,b,deal);
deal.Code="COMMITTED";
round("RESULT",b,a,deal);
deal.Code="UNCERTAIN";
round("RESULT",b,a,deal);
deal.Code="NO";
check(w.encode("RESULT",seed,b,a,deal)==null,"unknown settlement outcome");
view.Rows[1].Sale=7;
check(w.encode("VIEW",seed,a,b,view)==null,"duplicate sale identity");
view.Rows[1].Sale=6;
check(w.encode("VIEW",seed,a,b,view)==null,"unsorted rows");
view.Rows[1].Sale=9;
for(local i=0;i<10;++i) view.Rows.push({Seller=b,Sale=10+i,Count=1,Item="MR1,6,0,-1"});
check(w.encode("VIEW",seed,a,b,view)==null,"bounded view row count");
sale.Price <- 11;
check(w.encode("SALE",seed,b,a,sale)==null,"client price never accepted");
foreach(raw in ["ML1;SALE;01;0;0;7;1;MR1,1,0,-1","ML1;SALE;1;-0;0;7;1;MR1,1,0,-1",
                "ML1;SALE;1;0;0;0;1;MR1,1,0,-1","ML1;SALE;1;0;0;7;2;MR1,1,0,-1",
                "ML1;SALE;1;0;0;7;1;scripts/items/x","ML1;SALE;1;0;0;7;1;MR1,1,0,0",
                "ML1;SALE;1;0;0;7;1;MR1,4,0,11","ML1;SALE;1;0;0;7;1;MR1,07,0,-1",
                "ML1;SALE;1;1000000;0;7;1;MR1,1,0,-1","ML1;SALE;1;0;0;2147483648;1;MR1,1,0,-1"])
    check(w.read(raw,"1",b,a)==null,"invalid text "+raw);
check(w.encode("SALE","18446744073709551616",b,a,{X=0,Y=0,Sale=1,Count=1,Item="MR1,1,0,-1"})==null,"seed overflow");
check(w.read(s+"\n",seed,b,a)==null,"nonprintable");
local query={X=-12,Y=99,Request=2147483647,Revision=0};
local qt=round("QUERY",b,a,query);
check(w.read(qt,seed,b,a).Value.Request==2147483647,"query token");
check(w.encode("QUERY",seed,a,b,query)==null,"query host cannot send");
foreach(raw in ["ML1;QUERY;1;0;0;0;0","ML1;QUERY;1;0;0;2147483648;0",
                "ML1;QUERY;1;0;0;1;01","ML1;QUERY;1;0;0;1;-1",
                "ML1;QUERY;1;0;0;1;0;MR1,4,0,1","ML1;QUERY;1;0;0;1"])
    check(w.read(raw,"1",b,a)==null,"invalid query "+raw);
query.Price <- 11;
check(w.encode("QUERY",seed,b,a,query)==null,"query no price");
local disposition={X=-12,Y=99,Request=12,Seller=b,Sale=4,Count=1,Item="MR1,4,1000,3",Code="COMMITTED"};
local paid=round("DISPOSITION",a,b,disposition);
check(w.read(paid,seed,a,b).Value.Seller==b && w.encode("DISPOSITION",seed,b,a,disposition)==null,
      "host can confirm a purchase from the guest without exposing its wallet");
disposition.Seller=a;
check(w.encode("DISPOSITION",seed,a,b,disposition)==null,"no disposition of host goods");
print("BB_COOP_MARKET_LIVE_WIRE_PASS\n");

