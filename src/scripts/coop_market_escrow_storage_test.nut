dofile("src/scripts/coop_market_live_wire.nut");
dofile("src/scripts/coop_market_resale.nut");
dofile("src/scripts/coop_market_seller_escrow.nut");
dofile("src/scripts/coop_market_escrow_storage.nut");
local w=coop_market_live_wire,s=coop_market_escrow_storage,l=coop_market_resale;
function fresh(){local n=clone coop_market_seller_escrow;n.m=clone n.m;return n;}
function need(v,m){if(!v)throw m;}
local seed="300", a="party_A", b="party_B", body="MR1,4,1000,3",t="69,-75",
    stock={getItems=@()[]}, c={build=@(v){Record=v},encode=@(i)i.Record};
local rows=[{Sale=3,Town=t,Item=body,Status="LISTED",LastHostRequest=0},
    {Sale=5,Town=t,Item=body,Status="UNCERTAIN",LastHostRequest=17}];
local read=s.encode(seed,a,rows,w,l),n=fresh();
need(n.arm(a,c) && n.restoreCheckpoint(a,s.parse(seed,a,read,w,l),w,@(town)stock),"restore roles");
need(n.reserve(3,t,body,b,18) && !n.reserve(5,t,body,b,19),"known listing reconstructs detached item; uncertain not released");
need(s.parse(seed,b,read,w,l)==null && s.parse(seed,a,read+";",w,l)==null,"bad role and appended record");
need(n.checkpoint(a)==null,"no snapshot during reservation");
print("BB_COOP_MARKET_ESCROW_STORAGE=PASS\n");
