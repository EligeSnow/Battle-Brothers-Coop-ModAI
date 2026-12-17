dofile("src/scripts/coop_market_native_purchase.nut");
local module=coop_market_native_purchase;
function check(v,m){if(!v) throw m;}
function stash(initial) {
    return {Items=initial,getItems=function(){return this.Items;},
        hasEmptySlot=function(){return this.Items.find(null)!=null;},
        add=function(i){local n=this.Items.find(null);if(n==null)return null;this.Items[n]=i;return n;},
        removeByIndex=function(i){local o=this.Items[i];this.Items[i]=null;return o;}};
}
function fixture(initialFunds=500) {
    local m=clone module;m.m=clone m.m;
    check(m.arm("BB-COOP-MARKET-NATIVE-PURCHASE-QA-1"),"arm");
    local p=stash([null,null]), w=stash([null,null]), wallet={Funds=initialFunds}, town=77;
    local codec={build=@(body) {Body=body,getBuyPrice=@()80},encode=@(item) item.Body};
    return {Module=m,Player=p,Stock=w,Funds=wallet,Codec=codec,
        Scope=@() {Town=town,Stock=w,Player=p}, Balance=@() wallet.Funds};
}
function grant(token,body="MR1,1,7375,-1"){return {Token=token,Town=77,Body=body,Quote=80};}
local a=fixture(),calls=0;
local buy=function(i){++calls;a.Funds.Funds-=80;a.Player.add(a.Stock.removeByIndex(i));return {Result=0};};
check(a.Module.apply(grant("one"),a.Scope,a.Codec,a.Balance,buy)=="COMMITTED","buy exact item");
check(a.Module.apply(grant("one"),a.Scope,a.Codec,a.Balance,buy)=="COMMITTED" && calls==1 &&
    a.Funds.Funds==420 && a.Player.Items[0].Body=="MR1,1,7375,-1" && a.Stock.Items[0]==null,"retry, no duplicate");
check(a.Module.apply(grant("one","MR1,1,9000,-1"),a.Scope,a.Codec,a.Balance,buy)==null,"conflicting replay");
check(a.Module.apply(grant("two","MR1,2,1700,-1"),a.Scope,a.Codec,a.Balance,buy)=="COMMITTED" &&
    a.Funds.Funds==340 && a.Player.Items[1].Body=="MR1,2,1700,-1","second item same town");
check(a.Module.apply(grant("full"),a.Scope,a.Codec,a.Balance,buy)=="VERIFIED_NO_WRITE" && calls==2,
    "full stash no write");
local b=fixture();
check(b.Module.apply(grant("decline"),b.Scope,b.Codec,b.Balance,function(i){return {Result=66};})=="VERIFIED_NO_WRITE" &&
    b.Stock.Items[0]==null && b.Player.Items[0]==null && b.Funds.Funds==500,"clean up exact failed projection");
local c=fixture(), ambiguous=function(i){c.Funds.Funds-=80;return {Result=66};};
check(c.Module.apply(grant("ambiguous"),c.Scope,c.Codec,c.Balance,ambiguous)=="UNCERTAIN" &&
    c.Module.m.Frozen && c.Module.apply(grant("later"),c.Scope,c.Codec,c.Balance,ambiguous)==null,
    "freeze partial debit rather than buying again");
local d=fixture(30);
check(d.Module.apply(grant("too-poor"),d.Scope,d.Codec,d.Balance,function(i){throw "not allowed";})==
    "VERIFIED_NO_WRITE" && d.Funds.Funds==30 && d.Stock.Items[0]==null,"no funds no write");
local e=fixture();
e.Stock.Items[0]="unrelated";
e.Stock.Items[1]="also unrelated";
check(e.Module.apply(grant("fixed-full"),e.Scope,e.Codec,e.Balance,function(i){throw "not allowed";})==
    "VERIFIED_NO_WRITE" && e.Module.m.Reason=="shop-cannot-add" && e.Stock.Items.len()==2,
    "non-resizable stock declines without changing anything");
e.Stock.add=function(i){this.Items.push(i);return this.Items.len()-1;};
local flexible=function(i){e.Funds.Funds-=80;e.Player.add(e.Stock.removeByIndex(i));return {Result=0};};
check(e.Module.apply(grant("resizable-full"),e.Scope,e.Codec,e.Balance,flexible)=="COMMITTED" &&
    e.Stock.Items[0]=="unrelated" && e.Stock.Items[1]=="also unrelated" &&
    e.Player.Items[0].Body=="MR1,1,7375,-1" && e.Funds.Funds==420,
    "expandable stock which reports no empty slot can still complete");
local live=clone module, gate=true;
live.m=clone live.m;
check(live.armLive(@()gate),"live venue-gate arm");
gate=false;
check(live.apply(grant("closed"),a.Scope,a.Codec,a.Balance,buy)==null,"no write after live scope disappears");
print("BB_COOP_MARKET_NATIVE_PURCHASE_QA=PASS\n");
