dofile("src/scripts/coop_market_sale_observer.nut");
local baseCalls=0, coins=120, sold={getSellPrice=@()12}, stock={Items=[null],getItems=function(){return this.Items;}};
local stash={Items=[sold],getItems=function(){return this.Items;},getCapacity=@()1,
             getItemAtIndex=function(i){return {item=this.Items[i]};}};
this.inherit <- function(_path,_sub)
{
    if(_path!="scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module") throw _path;
    _sub.Stash <- stash;
    _sub.World <- {Assets={getMoney=@()coins}};
    _sub.getShop <- @()stock;
    _sub.new <- function(_p) {
        if(_p!="scripts/coop_market_sale_observer") return null;
        local n=clone coop_market_sale_observer; n.m=clone n.m; return n;
    };
    _sub.town_shop_dialog_module <- {onSwapItem=function(_args){
        ++baseCalls;
        if(_args[0]==0 && stash.Items[0]!=null) {coins+=12;stock.Items[0]=stash.Items[0];stash.Items[0]=null;}
        return {Result=0,Marker=_args[0]};
    }};
    return _sub;
};
dofile("src/scripts/coop_market_native_shop.nut");
local s=coop_market_native_shop, emitted=0, marker="BB-COOP-MARKET-NATIVE-SALE-QA-1";
function check(v,w){if(!v) throw w;}
local sell=[0,"world-town-screen-shop-dialog-module.stash",null,"world-town-screen-shop-dialog-module.shop"];
check(s.onSwapItem([1]).Marker==1 && baseCalls==1,"stock untouched before arm");
check(!s.armCoopMarketSale("wrong",null,null,null),"marker");
check(s.armCoopMarketSale(marker,@(screen) {Town=9,Stock=stock},@(item) "MR1,1,7375,-1",
    function(t,sk,i,body){check(t==9 && sk==stock && i==sold,"pinned stock");++emitted;}),"arm");
check(s.onSwapItem(sell).Marker==0 && emitted==1 && coins==132 && baseCalls==2,"ordinary sell once");
check(s.onSwapItem(sell).Marker==0 && emitted==1 && coins==132 && baseCalls==3,"no duplicate");
check(s.detachCoopMarketSale(marker) && !s.detachCoopMarketSale(marker),"detach");
check(s.onSwapItem([1]).Marker==1 && baseCalls==4 && emitted==1,"stock continues after detach");
print("BB_COOP_MARKET_NATIVE_SHOP_SEAM=PASS\n");
