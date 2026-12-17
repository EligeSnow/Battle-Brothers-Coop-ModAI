dofile("coop_market_sale_observer.nut");
local o=clone coop_market_sale_observer; o.m=clone o.m;
function check(v,w) { if(!v) throw w; }
function makeStash(a) { return {Items=a,getItems=function(){return this.Items;},
    getCapacity=function(){return this.Items.len();},
    getItemAtIndex=function(i){return {item=this.Items[i]};}}; }
local spear={Body="spear_7375",getSellPrice=function(){return 81;}};
local twin={Body="spear_7375",getSellPrice=function(){return 81;}};
local player=makeStash([spear,null]), stock=makeStash([twin,null]);
local balance=500, notices=[], shop={}, town=77;
local g=@() balance;
check(o.attach(shop,@(s) s==shop ? {Town=town,Stock=stock} : null,@(item) item.Body,
    function(t,s,i,b){notices.push([t,s,i,b]);}),"attach");
local sell=[0,"world-town-screen-shop-dialog-module.stash",null,"world-town-screen-shop-dialog-module.shop"];
local result={Result=0,Assets="stock"};
check(o.invoke(sell,player,g,@(a) result)==result && notices.len()==0,"no state change despite stock success");
check(o.invoke(sell,player,g,function(a) {
    player.Items[0]=null; stock.Items[1]=spear; balance+=81; return result;
})==result,"return unchanged");
check(notices.len()==1 && notices[0][0]==77 && notices[0][1]==stock && notices[0][2]==spear &&
    notices[0][2]!=twin && notices[0][3]=="spear_7375","exact sold instance despite duplicate condition");
check(o.invoke(sell,player,g,@(a) result)==result && notices.len()==1,"replay emits nothing");
player.Items[0]=spear; stock.Items[1]=null;
o.invoke(sell,player,g,function(a){ player.Items[0]=null; stock.Items[1]=spear; balance+=81; ++town; return result; });
check(notices.len()==1,"wrong market does not export");
local calls=0;
try {o.invoke(sell,player,g,function(a){++calls; throw "stock failure";});} catch(e) {check(e=="stock failure","preserve exception");}
check(calls==1 && !o.m.Busy,"native call exactly once");
print("BB_COOP_MARKET_SALE_OBSERVER=PASS\n");
