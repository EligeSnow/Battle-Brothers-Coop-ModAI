// Extends the standard merchant from the installed game at runtime.
this.coop_live_market_shop_screen <- this.inherit(
    "scripts/ui/screens/world/modules/world_town_screen/town_shop_dialog_module", {
    m={ CoopRows=null },

    function coopCloseStockRows()
    {
        local r=this.getroottable();
        if("CoopLiveMarketRuntime" in r) r.CoopLiveMarketRuntime.closed(this);
        this.m.CoopRows=null;
    },

    function clear()
    {
        this.coopCloseStockRows();
        this.town_shop_dialog_module.clear();
    },

    function coopDecorateStockRows(_data,_market)
    {
        if(_data==null || !("Shop" in _data) || typeof _data.Shop!="array") return;
        local pin=_market.scope();
        if(pin==null || pin.Screen!=this) return;
        local ui=this.m.CoopRows;
        if(ui==null)
        {
            ui={Shop=pin.Shop,Town=pin.Town,First=_data.Shop.len(),Slots={},ByID={},Active={}};
            this.m.CoopRows=ui;
        }
        if(ui.Shop!=pin.Shop || ui.Town!=pin.Town) return;
        ui.Active={};
        local nativeCount=_data.Shop.len(), rows=_market.m.View.rows();
        if(rows!=null)
        {
            foreach(row in rows.Rows)
            {
                if(!(row.ID in ui.ByID))
                {
                    if(ui.ByID.len()>=32) continue;
                    local slot=ui.First+ui.ByID.len();
                    ui.ByID[row.ID] <- slot;
                    ui.Slots[slot] <- row.ID;
                }
                local slot=ui.ByID[row.ID];
                // Native stock can grow. Never dispatch a formerly projected
                // index to the stock transaction until the window reopens.
                if(slot<nativeCount) continue;
                local body=_market.m.View.m.Rows[row.ID].Body,
                    object=_market.m.Codec.build(body), converted=[];
                if(object==null) continue;
                this.UIDataHelper.convertItemsToUIData([object],converted,this.Const.UI.ItemOwner.Shop);
                if(converted.len()!=1 || converted[0]==null) continue;
                local item=converted[0];
                item.id=-(1+slot);
                item.price=row.Price;
                while(_data.Shop.len()<=slot) _data.Shop.push(null);
                _data.Shop[slot]=item;
                if(!rows.Pending) ui.Active[slot] <- {ID=row.ID,Rev=rows.Revision};
            }
        }
        foreach(slot,id in ui.Slots)
            if(!(slot in ui.Active) && slot<_data.Shop.len() &&
                (_data.Shop[slot]!=null && _data.Shop[slot].id!=-(1+slot))) _data.Shop[slot]=null;
    },

    function coopRefreshStockRows(_payload=null)
    {
        local r=this.getroottable();
        if(!("CoopLiveMarketRuntime" in r) || this.m.JSHandle==null) return;
        local m=r.CoopLiveMarketRuntime, p=m.scope();
        if(p==null || p.Screen!=this) return;
        local data=_payload;
        if(data==null)
        {
            data={Shop=[]};
            this.UIDataHelper.convertItemsToUIData(p.Shop.getStash().getItems(),data.Shop,this.Const.UI.ItemOwner.Shop);
        }
        this.coopDecorateStockRows(data,m);
        if(_payload==null) this.m.JSHandle.asyncCall("loadShopData",data.Shop);
        else this.m.JSHandle.asyncCall("loadFromData",data);
    },

    function queryShopInformation()
    {
        local data=this.town_shop_dialog_module.queryShopInformation(), root=this.getroottable();
        if("CoopLiveMarketRuntime" in root && data!=null)
        {
            local key=root.CoopLiveMarketRuntime.opened(this);
            if(key!=null)
            {
                data.CoopMarketTown <- key;
                this.coopDecorateStockRows(data,root.CoopLiveMarketRuntime);
            }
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
        local root=this.getroottable(), ui=this.m.CoopRows;
        if(ui!=null && typeof _data=="array" && _data.len()==4)
        {
            local index=_data[0];
            if(_data[1]=="world-town-screen-shop-dialog-module.shop" &&
                typeof index=="integer" && index in ui.Slots)
            {
                if("CoopLiveMarketRuntime" in root && index in ui.Active &&
                    _data[2]==null && _data[3]=="world-town-screen-shop-dialog-module.stash")
                {
                    local row=ui.Active[index];
                    root.CoopLiveMarketRuntime.request(this,row.Rev,row.ID);
                }
                return null;
            }
            if(_data[3]=="world-town-screen-shop-dialog-module.shop" &&
                typeof _data[2]=="integer" && _data[2] in ui.Slots) return null;
        }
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
        this.coopDecorateStockRows(result,market);
        return result;
    }
});
