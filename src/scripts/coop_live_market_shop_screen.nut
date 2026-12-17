// Extends the standard merchant from the installed game at runtime.
this.coop_live_market_shop_screen <- this.inherit(
    "scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module", {
    function queryShopInformation()
    {
        local data=this.town_shop_dialog_module.queryShopInformation(), root=this.getroottable();
        if("CoopLiveMarketRuntime" in root && data!=null)
        {
            local key=root.CoopLiveMarketRuntime.opened(this);
            if(key!=null) data.CoopMarketTown <- key;
        }
        return data;
    },

    function onCoopMarketPurchase(_args)
    {
        local root=this.getroottable();
        if(!("CoopLiveMarketRuntime" in root) || typeof _args!="array" || _args.len()!=2)
            return {Accepted=false};
        return {Accepted=root.CoopLiveMarketRuntime.request(this,_args[0],_args[1])};
    },

    function onCoopMarketPanelClosed()
    {
        local root=this.getroottable();
        if("CoopLiveMarketRuntime" in root) root.CoopLiveMarketRuntime.closed(this);
    },

    function coopStockShopSwap(_data)
    {
        return this.town_shop_dialog_module.onSwapItem(_data);
    },

    function onSwapItem(_data)
    {
        local root=this.getroottable();
        if(!("CoopLiveMarketRuntime" in root)) return this.coopStockShopSwap(_data);
        local market=root.CoopLiveMarketRuntime,pin=market.scope();
        if(pin==null || pin.Screen!=this) return this.coopStockShopSwap(_data);
        local observer=this.new("scripts/coop_market_sale_observer"), scope=function(screen){
            local q=market.scope();
            return q==null || q.Screen!=screen ? null:{Town=q.ID,Stock=q.Shop.getStash()};
        };
        local changed=false, self=this, codec=market.m.Codec;
        if(!observer.attach(this,scope,function(item){return codec.encode(item);},
            function(t,stock,item,body){changed=market.observed(self,stock,item,body);}))
            return this.coopStockShopSwap(_data);
        local result=observer.invoke(_data,this.Stash,
            function(){return this.World.Assets.getMoney();}.bindenv(this),
            function(args){return this.coopStockShopSwap(args);}.bindenv(this));
        if(changed && result!=null && "Shop" in result)
        {
            result.Shop=[];
            this.UIDataHelper.convertItemsToUIData(this.m.Shop.getStash().getItems(),result.Shop,this.Const.UI.ItemOwner.Shop);
        }
        return result;
    }
});
