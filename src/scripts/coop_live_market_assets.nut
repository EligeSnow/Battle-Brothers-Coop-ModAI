// Register authored partner-goods styling on an already available supported
// UI hook provider. Without one, do not silently pretend the panel loaded.
this.coop_live_market_assets <- {
    m={Provider=null,Registered=false},
    function register(_root)
    {
        if(this.m.Registered || _root==null) return false;
        local h=null;
        if("Hooks" in _root)
        {
            h=_root.Hooks;
            if(h==null || !("registerJS" in h) || !("registerCSS" in h)) return false;
            h.registerJS("ui/mods/bbcoop/coop_market_partner_goods.js");
            h.registerJS("ui/mods/bbcoop/coop_market_shop_integration.js");
            h.registerCSS("ui/mods/bbcoop/coop_market_partner_goods.css");
            this.m.Provider="modern";
        }
        else
        {
            if(!("mods_registerJS" in _root) || !("mods_registerCSS" in _root)) return false;
            _root.mods_registerJS("bbcoop/coop_market_partner_goods.js");
            _root.mods_registerJS("bbcoop/coop_market_shop_integration.js");
            _root.mods_registerCSS("bbcoop/coop_market_partner_goods.css");
            this.m.Provider="legacy";
        }
        this.m.Registered=true;
        return true;
    }
};
