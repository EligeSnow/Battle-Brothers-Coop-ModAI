// Opt-in native stock shop input seam for isolated v9 test roles only.
this.coop_market_native_shop <- this.inherit(
    "scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module", {
    m={ CoopMarketObserver=null },

    function armCoopMarketSale(_marker,_scope,_fingerprint,_emit)
    {
        if(_marker!="BB-COOP-MARKET-NATIVE-SALE-QA-1" || this.m.CoopMarketObserver!=null ||
           this.getShop()==null) return false;
        local observer=this.new("scripts/coop_market_sale_observer");
        if(observer==null || !observer.attach(this,_scope,_fingerprint,_emit)) return false;
        this.m.CoopMarketObserver=observer;
        return true;
    },

    function detachCoopMarketSale(_marker)
    {
        if(_marker!="BB-COOP-MARKET-NATIVE-SALE-QA-1" || this.m.CoopMarketObserver==null)
            return false;
        this.m.CoopMarketObserver=null;
        return true;
    },

    function onSwapItem(_args)
    {
        if(this.m.CoopMarketObserver==null)
            return this.town_shop_dialog_module.onSwapItem(_args);
        return this.m.CoopMarketObserver.invoke(_args,this.Stash,
            function(){return this.World.Assets.getMoney();}.bindenv(this),
            function(args){return this.town_shop_dialog_module.onSwapItem(args);}.bindenv(this));
    }
});
