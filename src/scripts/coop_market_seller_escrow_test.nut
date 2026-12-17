dofile("src/scripts/coop_market_seller_escrow.nut");
local module=coop_market_seller_escrow;
function need(c,m){if(!c)throw m;}
local e=clone module;e.m=clone e.m;
local body="MR1,4,1000,3", first={Body=body}, second={Body=body};
local stock={Items=[first,second],getItems=function(){return this.Items;},
    removeByIndex=function(i){return this.Items.remove(i);},
    add=function(o){this.Items.push(o);return this.Items.len()-1;}};
local codec={encode=@(i) i.Body};
need(e.arm("party_A",codec),"arm");
need(e.holdObservedSale(7,"69,-75",stock,first,body) && stock.Items.len()==1 && stock.Items[0]==second,
    "only the exact native sold object is held");
need(e.holdObservedSale(7,"69,-75",stock,first,body) && stock.Items.len()==1,"observation replay does not remove another identical object");
need(e.markPublished(7) && !e.putBackUnpublished(7),"no seller-side duplicate from a listed sale");
need(e.reserve(7,"69,-75",body,"party_B",21) && !e.reserve(7,"69,-75",body,"party_B",22),
    "one exact buyer");
need(e.settle(7,"party_B",21,"VERIFIED_NO_WRITE") && e.reserve(7,"69,-75",body,"party_B",22),
    "explicit no-write releases only the reservation");
need(!e.settle(7,"party_B",21,"COMMITTED") && e.settle(7,"party_B",22,"COMMITTED") &&
     e.settle(7,"party_B",22,"COMMITTED") && stock.Items[0]==second,"duplicate/existing final");
need(e.holdObservedSale(8,"69,-75",stock,second,body) &&
    e.putBackUnpublished(8) && !e.putBackUnpublished(8) && stock.Items.len()==1 && stock.Items[0]==second,
    "return original only before release");
print("BB_COOP_MARKET_SELLER_ESCROW=PASS\n");
