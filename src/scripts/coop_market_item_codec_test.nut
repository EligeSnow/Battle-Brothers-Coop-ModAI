dofile("coop_market_item_codec.nut");
local c=clone coop_market_item_codec; c.m=clone c.m;
function check(v,w){if(!v) throw w;}
function newItem(path) {
    local ac=path.find("/ammo/")!=null ? 10 : path.find("/weapons/")!=null ? 0 : -1;
    local row={m={Condition=48.0,ConditionMax=48.0,Ammo=ac,Sold=false,Variant=0,Value=120},
        ID=path,getID=function(){return this.ID;},getName=function(){return this.ID;},
        getVariant=function(){return this.m.Variant;},getPriceMult=@()1.0,getValue=function(){return this.m.Value*this.m.Condition/48.0;},
        setCondition=function(n){this.m.Condition=n;},setSold=function(v){this.m.Sold=v;}};
    if(ac>=0) {
        row.getAmmo <- function(){return this.m.Ammo;};
        row.getAmmoMax <- function(){return ac;};
        row.setAmmo <- function(n){this.m.Ammo=n;};
    }
    return row;
}
check(c.configure(newItem),"catalogue");
local spear=newItem("scripts/items/weapons/militia_spear"); spear.m.Condition=7.375;
local inherited=spear.m; spear.m={Condition=7.375}; spear.m.setdelegate(inherited);
local row=c.encode(spear);
check(row=="MR1,1,7375,-1","exact worn spear");
local received=c.build(row);
check(received!=null && received!=spear && received.m.Condition==7.375 && received.m.Sold,"native resale flag");
local quiver=newItem("scripts/items/ammo/quiver_of_bolts"); quiver.m.Ammo=3;
check(c.build(c.encode(quiver)).m.Ammo==3,"three bolts preserved");
spear.m.Condition=7.3756;
check(c.encode(spear)==null,"no approximate condition");
spear.m.Condition=7.375; spear.m.Variant=2;
check(c.encode(spear)==null,"unsupported variant stays local");
check(c.build("MR1,0,7375,-1")==null && c.build("MR1,1,7375,0")==null &&
    c.build("MR1,4,0,11")==null && c.build("MR1,1,48001,-1")==null &&
    c.build("MR1,../../fake,7375,-1")==null,"reject untrusted rows");
print("BB_COOP_MARKET_ITEM_CODEC=PASS\n");
