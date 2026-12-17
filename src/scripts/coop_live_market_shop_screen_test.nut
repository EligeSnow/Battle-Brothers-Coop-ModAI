local root=this,pathSeen=null;
this.inherit <- function(path,sub)
{
    sub.getroottable <- @()root;
    sub.town_shop_dialog_module <- {queryShopInformation=@() {Title="Stock"},onSwapItem=@(d) {Result=0}};
    return sub;
};
this.new <- function(path){pathSeen=path;return {Path=path};};
dofile("src/scripts/coop_live_market_shop_screen.nut");
dofile("src/scripts/coop_live_market_town_screen.nut");
local town=coop_live_market_town_screen,shop=coop_live_market_shop_screen;
local stock="scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module";
if(town.new(stock).Path!="scripts/coop_live_market_shop_screen") throw "market class";
if(town.new("scripts/other").Path!="scripts/other") throw "no other class changed";
if(shop.queryShopInformation().Title!="Stock" || shop.onCoopMarketPurchase([2,"party_A:1"]).Accepted ||
   shop.onSwapItem([]).Result!=0) throw "stock when not armed";
this.CoopLiveMarketRuntime <- {
    opened=function(s){if(s!=shop)throw "scope";return "69,75";},
    request=function(s,r,id){return s==shop && r==2 && id=="party_A:1";},
    closed=function(s){if(s!=shop)throw "wrong close";}
};
if(shop.queryShopInformation().CoopMarketTown!="69,75" || !shop.onCoopMarketPurchase([2,"party_A:1"]).Accepted)
    throw "market scope and explicit click";
shop.onCoopMarketPanelClosed();
print("BB_COOP_AUTHORED_MARKET_CLASSES=PASS\n");
