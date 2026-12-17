function must(v,m){if(!v)throw m;}
dofile("src/scripts/coop_item_claim_stock_factory.nut");
dofile("src/scripts/coop_item_trophy_split.nut");
local f=coop_item_claim_stock_factory, c=coop_item_trophy_split;
local original=null, n=0, seen={}, byHash={}, creations=0, writes=0, singleton=null;
foreach(i,p in f.Profiles){ local name="scripts/items/"+p[0]; seen[name] <- {P=p,Hash=i+10}; byHash[i+10] <- name+".nut"; }
local io={scriptFilenameByHash=function(h){return byHash[h];},
    scriptHashByFilename=function(path){foreach(h,name in byHash)if(name==path)return h;return 0;}};
local stockConst={Items={ItemType={Named=16,Legendary=8},AmmoType={Bolts=2}},ItemSlot={None=0}};
local make=function(path){
    ++creations;
    if(singleton!=null)return singleton;
    local e=seen[path],p=e.P, wp=typeof p[6]=="array";
    return {m={Value=p[5],Condition=p[3].tofloat(),ConditionMax=p[3],RangeMin=1,RangeMax=1,
        RegularDamage=wp?p[6][0]:0,RegularDamageMax=wp?p[6][1]:0,ArmorDamageMult=wp?p[6][2]:0,
        DirectDamageMult=wp?p[6][3]:0,StaminaModifier=wp?p[6][4]:(p[6]==null?0:p[6])},
        ClassNameHash=e.Hash, Raw="-"+(++n), Variant=p[4], Named=false, Legendary=false, Container=null, Slot=0,
        Magic=p[6]==null?0:77, Bought=false, Sold=false, Price=1.0, Upgrade=null, Ammo=p[6]==null?10:0,
        getID=function(){return p[1];},getName=function(){return p[2];},getVariant=function(){return this.Variant;},
        getInstanceID=function(){return this.Raw;},getMagicNumber=function(){return this.Magic;},
        getPriceMult=function(){return this.Price;},isItemType=function(mask){return mask==16?this.Named:this.Legendary;},
        getAmmo=function(){return this.Ammo;},getAmmoMax=function(){return p[6]==null?10:0;},
        getAmmoType=function(){return 2;},getUpgrade=function(){return this.Upgrade;},getContainer=function(){return this.Container;},
        getCurrentSlotType=function(){return this.Slot;},isSold=function(){return this.Sold;},isBought=function(){return this.Bought;},
        setCondition=function(h){++writes;this.m.Condition=h;},setAmmo=function(a){++writes;this.Ammo=a;}};
};
must(!f.configure("off",make,io,stockConst),"gate");
must(f.configure("BB-COOP-ITEM-CLAIM-STOCK-GOG-15015-QA-1",make,io,stockConst),"native profile");
must(f.configureCodec(c) && c.Paths.len()==9 && creations==9,"codec routes");
must(f.factory("scripts/items/shields/wooden_shield")==null &&
    f.factory("scripts/items/weapons/light_crossbow")==null && f.factory("../arbitrary")==null &&
    creations==9,"no excluded or arbitrary constructor");
original=make("scripts/items/weapons/knife"); original.m.Condition=13.37;
original.Container={live=true};
local r=f.sense(original);
must(r!=null && r.HP==1337 && r.Cap==3200 && r.Instance>0 && r.Variant==0 && r.Raw[0]==45,"stock shape");
must(!f.write(original,44,-1) && writes==0 && original.m.Condition==13.37,"original cannot be written");
local distinct=make("scripts/items/weapons/knife"); distinct.Raw=original.Raw;
must(f.sense(distinct)==null,"reject native ID collision");
original.Named=true;must(f.sense(original)==null,"named");
original.Named=false;original.Legendary=true;must(f.sense(original)==null,"legendary");
original.Legendary=false;original.Variant=1;must(f.sense(original)==null,"market modified variant");
original.Variant=0;original.m.RegularDamage=6;must(f.sense(original)==null,"altered stats");
original.m.RegularDamage=15;original.m.Condition=13.371;must(f.sense(original)==null,"no rounding away changed exact state");
original.m.Condition=13.37; original.Sold=true;must(f.sense(original)==null,"sold flag not on wire");
original.Sold=false; original.Magic=255;must(f.sense(original)==null,"nonstock magic");
original.Magic=77;
local armor=make("scripts/items/armor/ragged_surcoat");armor.Upgrade={};
must(f.sense(armor)==null,"upgraded armor");
singleton=original;must(f.factory("scripts/items/weapons/knife")==null,"reject original alias from creator");singleton=null;
local fresh=f.factory("scripts/items/ammo/quiver_of_bolts");
must(fresh!=null && f.write(fresh,75,7) && !f.write(fresh,50,6) && writes==2,"once exact detached ammo");
fresh.Container={live=true};
local read=f.sense(fresh);
must(read.Ammo==7 && read.AmmoCap==10 && read.HP==75 && !f.write(fresh,10,5),"read exact after transfer no second write");
local captured=c.capture([original,fresh]), wire=c.encode("5","6","7",captured.Rows);
must(wire!=null && c.decode("5","6","7",wire).len()==2 && c.capture([original,original])==null,"ITL1 stock profile");
function makeTransientStockCodec()
{
    local helper=clone f, codec=clone c;
    helper.m=clone f.m; helper.m.Create=null; helper.m.Next=0;
    codec.m=clone c.m; codec.m.Ready=false;
    must(helper.configure("BB-COOP-ITEM-CLAIM-STOCK-GOG-15015-QA-1",make,io,stockConst) &&
        helper.configureCodec(codec),"configure temporary stock factory");
    return codec;
}
local retained=makeTransientStockCodec();
collectgarbage();
local delayed=retained.capture([original]);
must(delayed!=null && delayed.Rows[0].HP==1337,"factory survives across manifest wait and collection");
print("BB_LOOT_STOCK_FACTORY_QA=PASS pinned_shapes exact_centi_ammo_variant local_native_id no_live_writes modified_refused delayed_factory\n");
