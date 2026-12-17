dofile("src/scripts/coop_market_live_view.nut");
local module=coop_market_live_view;
function need(c,m){if(!c)throw m;}
local town="69,-75", body="MR1,4,1000,3", first="party_A:3", second="party_B:4";
local s={},other={},shop={},calls=0;
local pin={Screen=s,Shop=shop,Town=town,Live=true};
local codec={build=@(p) p=="MR1,4,1000,3" ?
    {Body=p,getName=@() "Bolts",getBuyPrice=@() 39}:null,encode=@(i) i.Body};
local v=clone module;v.m=clone v.m;
need(v.attach(codec,@()pin,function(t,id,b){need(t==town && b==body,"exact scope");++calls;return "123";}),"attach");
local current={Town=town,Revision=3,Rows=[{ID=first,Body=body},{ID=second,Body=body}]};
need(v.replace(current) && v.rows().Rows[0].Price==39 && calls==0,"display exact stock rows, no automatic buy");
need(!v.replace(current) && v.requestFromUI(other,3,first)==null &&
    v.requestFromUI(s,2,first)==null,"no stale revision or other screen");
local bad={Town=town,Revision=4,Rows=[{ID=first,Body="invalid"}]};
need(!v.replace(bad) && v.rows().Rows.len()==2,"malformed view has no side effect");
need(v.requestFromUI(s,3,first)=="123" && v.requestFromUI(s,3,second)==null && calls==1,"one explicit order");
need(!v.settle("someone else's token","COMMITTED") && v.rows().Pending,"ignore different purchase");
need(v.settle("123","COMMITTED") && v.rows().Rows.len()==1 && v.rows().Rows[0].ID==second,"drop only paid row");
need(v.requestFromUI(s,3,first)==null && v.requestFromUI(s,3,second)=="123","distinct identical physical inventory");
pin.Live=false;
v.hide();
need(v.rows()==null && v.m.Closed && !v.settle("123","COMMITTED"),"loss while pending fail-closed");
print("BB_COOP_MARKET_LIVE_VIEW=PASS\n");
