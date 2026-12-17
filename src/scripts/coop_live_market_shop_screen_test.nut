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
local native=0, requested=[], rows={Rows=[{ID="party_A:1",Price=12},{ID="party_B:2",Price=17}],Pending=false,Revision=8};
local entries={};
entries["party_A:1"] <- {Body="one"};
entries["party_B:2"] <- {Body="two"};
shop.Const <- {UI={ItemOwner={Shop=3}}};
shop.UIDataHelper <- {convertItemsToUIData=function(a,b,q){foreach(x in a)b.push({id=10,price=10});}};
root.CoopLiveMarketRuntime.scope <- @() {Screen=shop,Shop="store",Town="69,75"};
root.CoopLiveMarketRuntime.m <- {View={m={Rows=entries},rows=@()rows},Codec={build=@(b) b}};
root.CoopLiveMarketRuntime.request = function(s,r,id){requested.push([r,id]);return true;};
shop.coopStockShopSwap = function(d){++native;return {Result=0};};
local data={Shop=[{id=777},null]};
shop.coopDecorateStockRows(data,root.CoopLiveMarketRuntime);
if(data.Shop.len()!=4 || data.Shop[0].id!=777 || data.Shop[2].price!=12 || data.Shop[3].price!=17)
    throw "two partner rows projected";
local stockOwner="world-town-screen-shop-dialog-module.shop", stashOwner="world-town-screen-shop-dialog-module.stash";
shop.onSwapItem([2,stockOwner,null,stashOwner]);
shop.onSwapItem([3,stockOwner,0,stashOwner]);
shop.onSwapItem([0,stashOwner,3,stockOwner]);
if(native!=0 || requested.len()!=1 || requested[0][0]!=8 || requested[0][1]!="party_A:1")
    throw "only exact partner right click";
rows.Rows.remove(0);++rows.Revision;
data={Shop=[{id=777},null,{id=123}]};
shop.coopDecorateStockRows(data,root.CoopLiveMarketRuntime);
shop.onSwapItem([2,stockOwner,null,stashOwner]);
shop.onSwapItem([3,stockOwner,null,stashOwner]);
if(data.Shop[2]!=null || native!=0 || requested.len()!=2 || requested[1][1]!="party_B:2")
    throw "expired row never rebinds as ordinary stock";
rows.Pending=true;
data={Shop=[{id=777},null]};
shop.coopDecorateStockRows(data,root.CoopLiveMarketRuntime);
shop.onSwapItem([3,stockOwner,null,stashOwner]);
if(requested.len()!=2 || native!=0) throw "pending locked";
print("BB_COOP_AUTHORED_MARKET_CLASSES=PASS\n");
