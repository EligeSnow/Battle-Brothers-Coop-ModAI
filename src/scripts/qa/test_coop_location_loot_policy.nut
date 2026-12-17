dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_campaign_loot_qa.nut");
dofile("src/scripts/coop_location_loot.nut");
function require(_v,_label){if (!_v) throw "LOCATION_LOOT_TEST_"+_label;}
function item(_id,_n,_instance)
{
    return {getID=function(){return _id;},getAmount=function(){return _n;},
        getInstanceID=function(){return _instance;}};
}
local stash={Placed=0,isResizable=function(){return false;},getNumberOfEmptySlots=function(){return 1;},
    add=function(_){return this.Placed++;}};
local c=clone ::coop_location_loot;
c.m=clone ::coop_location_loot.m;
c.new <- function(_p){
    if (_p == "scripts/coop_campaign_loot_qa") return ::coop_campaign_loot_qa;
    if (_p == "scripts/coop_encounter_snapshot") return ::coop_encounter_snapshot;
    throw "unexpected helper";
};
local s={Calls=0,isAlive=function(){return true;},isLocation=function(){return true;},
    onDropLootForPlayer=function(pool){
        ++this.Calls;
        pool.extend([item("supplies.money",120,1),item("supplies.money",35,2),
            item("supplies.ammo",17,3),item("supplies.armor_parts",5,4),
            item("supplies.medicine",3,5),item("loot.silver_bowl",0,6)]);
    }};
local a=c.stock(s);
require(s.Calls==1 && a != null && a.Supplies[0]==155 && a.Supplies[1]==17 &&
    a.Supplies[2]==5 && a.Supplies[3]==3 && a.Items.len()==1,"STOCK_SUPPLY_EXTRACTION");
local state={Encounter="8",Opponent="42"};
local wire=c.wire("123",state,a.Supplies);
require(c.read("123",state,wire)[0]==155,"ROUNDTRIP");
require(c.read("123",{Encounter="8",Opponent="43"},wire)==null,"WRONG_SITE");
require(c.read("123",state,wire+";supplies=1,0,0,0")==null,"EXTRA_FIELDS");
require(!c.writeOwnerItems(stash),"UNCONFIRMED_ITEM");
c.m.Captured=a;c.m.Accepted=a.Supplies;
require(c.writeOwnerItems(stash) && !c.writeOwnerItems(stash) && stash.Placed==1,"STOCK_ITEM_ONCE");
print("BB_LOCATION_STOCK_LOOT_POLICY_PASS\n");
