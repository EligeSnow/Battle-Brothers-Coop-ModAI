dofile("src/scripts/coop_live_market_assets.nut");
local module=coop_live_market_assets, list=[], a=clone module, b=clone module;
a.m=clone a.m;b.m=clone b.m;
function need(c,m){if(!c)throw m;}
local root={mods_registerJS=function(p){list.push("js:"+p);},mods_registerCSS=function(p){list.push("css:"+p);}};
need(!a.register({}) && list.len()==0 && a.register(root) && list.len()==3 &&
    !a.register(root) && list.len()==3,"safe legacy registration once");
root.Hooks <- {registerJS=function(p){list.push("mjs:"+p);},registerCSS=function(p){list.push("mcss:"+p);}};
need(b.register(root) && list[3]=="mjs:ui/mods/bbcoop/coop_market_partner_goods.js" &&
    list[5]=="mcss:ui/mods/bbcoop/coop_market_partner_goods.css","prefer existing modern provider");
print("BB_COOP_AUTHORED_MARKET_ASSET_REGISTRATION=PASS\n");
