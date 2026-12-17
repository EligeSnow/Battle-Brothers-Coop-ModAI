// Isolated stock shop cross-client probe. Does not replicate items or change the real game.
this.coop_market_stock_probe <- {
    m={At=null, Body=null, Rev=null, Done=false, Share=false, Held=null, Seen=false,
       Requested=false, Removed=false, GrantRev=null, Purchased=false, Acknowledged=false, Codec=null, AppQA=false, Armed=false, Seller="party_A", StockShop=false, Kind=null, Purchase=null},

    function configure(_share,_appQA=false,_reverse=false,_stockShop=false,_fixture="Spear")
    {
        if (typeof _share != "bool" || typeof _reverse != "bool" ||
            (_reverse && (!_appQA || !_share)) || this.m.At != null) return false;
        this.m.Seller=_reverse ? "party_B" : "party_A";
        this.m.Share=_share;
        this.m.StockShop=_stockShop;
        local kinds={
            Spear={Path="weapons/militia_spear",Body="MR1,1,7375,-1",Signature="weapon.militia_spear:7375",Condition=7.375,Ammo=-1},
            Surcoat={Path="armor/ragged_surcoat",Body="MR1,5,17250,-1",Signature="armor.body.rugged_surcoat:17250",Condition=17.25,Ammo=-1},
            Bolts={Path="ammo/quiver_of_bolts",Body="MR1,4,1000,3",Signature="ammo.bolts:1000:3",Condition=1.0,Ammo=3}
        };
        if(!(_fixture in kinds)) return false;
        this.m.Kind=kinds[_fixture];
        this.m.Purchase=this.new("scripts/coop_market_native_purchase");
        if(!this.m.Purchase.arm("BB-COOP-MARKET-NATIVE-PURCHASE-QA-1")) return false;
        this.m.AppQA=_appQA;
        this.m.Codec=this.new("scripts/coop_market_item_codec");
        if (!this.m.Codec.configure(function(path){ return this.new(path); }.bindenv(this))) throw "MARKET_VISIBILITY_QA_CODEC "+this.m.Codec.m.Refusal;
        return true;
    },

    function locate(_world,_x=null,_y=null)
    {
        foreach(town in _world.EntityManager.getSettlements())
        {
            if (town == null || !town.isEnterable() || town.getTile() == null) continue;
            local shop=town.getBuilding("building.marketplace"), p=town.getTile().Coords;
            if (shop == null || _x != null && (p.X != _x || p.Y != _y)) continue;
            return {Town=town,Shop=shop,X=p.X,Y=p.Y};
        }
        return null;
    },

    function conditionKey(_item)
    {
        if(_item==null) return "";
        local ammo="";
        try {if(_item.getAmmoMax()>0) ammo=":"+_item.getAmmo();}catch(e){}
        return _item.getID()+":"+(_item.m.Condition*1000).tointeger()+ammo;
    },

    function stockCount(_stock,_signature)
    {
        local n=0;
        foreach(item in _stock.getItems()) if (this.conditionKey(item) == _signature) ++n;
        return n;
    },

    function sell(_worldState,_market,_root)
    {
        _market.Town.updateShop(true);
        local stash=this.World.Assets.getStash(), stock=_market.Shop.getStash();
        local kind=this.m.Kind;
        local sold=this.new("scripts/items/"+kind.Path);
        // Distinct fixture state identifies the sale without sending a process-local ID.
        sold.setCondition(kind.Condition);
        if(kind.Ammo>=0) sold.setAmmo(kind.Ammo);
        local signature=this.conditionKey(sold), before=this.World.Assets.getMoney();
        local body=this.m.Codec.encode(sold);
        if (body != kind.Body || signature!=kind.Signature) throw "MARKET_VISIBILITY_QA_NATIVE_CODEC";
        if (stock == null || stash == null || !stash.hasEmptySlot() || this.stockCount(stock,signature) != 0)
            throw "MARKET_VISIBILITY_QA_STAGING";
        local idx=stash.add(sold);
        if (idx == null) throw "MARKET_VISIBILITY_QA_SELL_TERMS";
        local screen=_worldState.getTownScreen().getShopDialogModule();
        _worldState.setLastEnteredTown(_market.Town);
        screen.setShop(_market.Shop);
        local paid=sold.getSellPrice();
        if (paid < 1) throw "MARKET_VISIBILITY_QA_SELL_TERMS";
        local observed=null, codec=this.m.Codec, result=null;
        local pin=function(s){return s==screen && s.getShop()==_market.Shop ? {Town=_market.Town.getID(),Stock=stock} : null;};
        local fingerprint=function(i){return codec.encode(i);};
        local notice=function(t,s,i,b){observed={Town=t,Stock=s,Object=i,Body=b};};
        local gesture=[idx,"world-town-screen-shop-dialog-module.stash",null,"world-town-screen-shop-dialog-module.shop"];
        if(this.m.StockShop)
        {
            local marker="BB-COOP-MARKET-NATIVE-SALE-QA-1";
            if(!screen.armCoopMarketSale(marker,pin,fingerprint,notice))
                throw "MARKET_VISIBILITY_QA_NATIVE_SHOP_NOT_ARMED";
            result=screen.onSwapItem(gesture);
            if(!screen.detachCoopMarketSale(marker)) throw "MARKET_VISIBILITY_QA_NATIVE_SHOP_NOT_DETACHED";
            this.logInfo("COOP_MARKET_QA_NATIVE_SHOP role="+this.m.Seller);
        }
        else
        {
            local tap=this.new("scripts/coop_market_sale_observer");
            if(!tap.attach(screen,pin,fingerprint,notice)) throw "MARKET_VISIBILITY_QA_SALE_ADAPTER";
            result=tap.invoke(gesture,stash,function(){return this.World.Assets.getMoney();}.bindenv(this),
                function(args){return screen.onSwapItem(args);});
        }
        if (observed==null || observed.Town!=_market.Town.getID() || observed.Stock!=stock ||
            observed.Object!=sold || observed.Body!=body) throw "MARKET_VISIBILITY_QA_NATIVE_SALE_NOT_OBSERVED";
        screen.setShop(null);
        _worldState.m.LastEnteredTown=null;
        if (result == null || result.Result != 0 || this.World.Assets.getMoney() != before+paid ||
            this.stockCount(stash,signature) != 0 || this.stockCount(stock,signature) != 1)
            throw "MARKET_VISIBILITY_QA_STOCK_SALE_FAILED";
        if (this.m.Share) this.m.Held={Market=_market,Item=sold,Signature=signature,Balance=before+paid};
        this.logInfo("COOP_MARKET_VISIBILITY_QA_SOLD role="+this.m.Seller+" nativeStock=1 wallet=1");
        return "NPSB1;rev=0;MARKET_QA1;seed="+_root.coopNativeSessionSeed()+";town="+
            _market.X+","+_market.Y+";item="+signature;
    },

    // Exclusive QA use of an existing authenticated world vote lane.
    // Never install this as a general market protocol or run beside a vote.
    function claimVote(_root,_done)
    {
        return "QV1;seed="+_root.coopNativeSessionSeed()+";rev=1;offer=781;nonce="+
            (_done ? 44 : 43)+";vote="+(_done ? 0 : 1);
    },

    function grant(_root,_market,_signature)
    {
        return "NPSB1;rev=0;MARKET_QA_GRANT1;seed="+_root.coopNativeSessionSeed()+";town="+
            _market.X+","+_market.Y+";item="+_signature;
    },

    function publishDown(_root,_doc)
    {
        return this.m.AppQA ? _root.coopNativePublishApplicationQA("m|"+_doc) :
            _root.coopNativePublishNpcEntityStream(_doc);
    },

    function ackDown(_root)
    {
        return this.m.AppQA ? _root.coopNativeApplicationAckedQA("m") :
            _root.coopNativeNpcEntityStreamAckedRevision();
    },

    function readDown(_root)
    {
        return this.m.AppQA ? _root.coopNativeTakeApplicationQA("m") :
            _root.coopNativeNextNpcEntityStream();
    },

    function publishUp(_root,_doc)
    {
        if (!this.m.AppQA) return _root.coopNativePublishGuestTactical(_doc) == "QUEUED";
        return _root.coopNativePublishApplicationQA("m|"+_doc).find("QUEUED:") == 0;
    },

    function readUp(_root)
    {
        return this.m.AppQA ? _root.coopNativeTakeApplicationQA("m") : _root.coopNativeTakeGuestTactical();
    }


    function hostGrant(_root)
    {
        if (this.m.GrantRev != null)
        {
            if (this.ackDown(_root) != this.m.GrantRev) return;
            local completed=this.readUp(_root);
            if (completed == "UNAVAILABLE") return;
            if (completed != this.claimVote(_root,true) ||
                this.World.Assets.getMoney() != this.m.Held.Balance) throw "MARKET_VISIBILITY_QA_BAD_PURCHASE_ACK";
            this.m.Done=true;
            this.logInfo("COOP_MARKET_QA_TRANSFER_CONFIRMED role="+this.m.Seller+" nativeStock=0 sellerPaidOnce=1");
            return;
        }
        local held=this.m.Held, stock=held.Market.Shop.getStash();
        if (!this.m.Removed)
        {
            local ask=this.readUp(_root);
            if (ask == "UNAVAILABLE") return;
            if (ask != this.claimVote(_root,false) || this.stockCount(stock,held.Signature) != 1)
                throw "MARKET_VISIBILITY_QA_BAD_CLAIM";
            local at=null;
            foreach(i,item in stock.getItems()) if (item == held.Item) {at=i;break;}
            if (at == null || stock.removeByIndex(at) != held.Item || this.stockCount(stock,held.Signature) != 0)
                throw "MARKET_VISIBILITY_QA_HOST_REMOVAL";
            this.m.Removed=true;
        }
        local q=this.publishDown(_root,this.grant(_root,held.Market,held.Signature));
        if (q.find("QUEUED:") == 0) this.m.GrantRev=q.slice(7);
    },

    function guestPurchase(_root,_worldState)
    {
        if (this.m.Purchased)
        {
            if (this.publishUp(_root,this.claimVote(_root,true)))
                this.m.Done=true;
            return;
        }
        if (!this.m.Requested)
        {
            if (this.publishUp(_root,this.claimVote(_root,false))) this.m.Requested=true;
            return;
        }
        local doc=this.readDown(_root);
        if (doc == "UNAVAILABLE") return;
        local held=this.m.Held, market=held.Market, stock=market.Shop.getStash(), stash=this.World.Assets.getStash();
        if (doc != this.grant(_root,market,held.Signature) || stash == null || !stash.hasEmptySlot() ||
            this.stockCount(stock,held.Signature) != 0 || this.stockCount(stash,held.Signature) != 0)
            throw "MARKET_VISIBILITY_QA_GUEST_PRECONDITION";
        local kind=this.m.Kind, preview=this.m.Codec.build(kind.Body);
        if(preview==null || this.conditionKey(preview)!=held.Signature)
            throw "MARKET_VISIBILITY_QA_NATIVE_ITEM_BUILD";
        _worldState.setLastEnteredTown(market.Town);
        local screen=_worldState.getTownScreen().getShopDialogModule();
        screen.setShop(market.Shop);
        local price=preview.getBuyPrice(), before=this.World.Assets.getMoney();
        if(price<1 || price!=price.tointeger()) throw "MARKET_VISIBILITY_QA_NATIVE_QUOTE";
        local townID=market.Town.getID();
        local result=this.m.Purchase.apply({Token="market-qa:"+_root.coopNativeSessionSeed()+":"+held.Signature,
            Town=townID,Body=kind.Body,Quote=price.tointeger()},
            function(){return screen.getShop()==market.Shop ? {Town=townID,Stock=stock,Player=stash}:null;},
            this.m.Codec,
            function(){return this.World.Assets.getMoney();}.bindenv(this),
            function(i){return screen.onSwapItem([i,"world-town-screen-shop-dialog-module.shop",null,
                "world-town-screen-shop-dialog-module.stash"]);});
        screen.setShop(null);
        _worldState.m.LastEnteredTown=null;
        if(result!="COMMITTED" || this.World.Assets.getMoney()!=before-price ||
            this.stockCount(stash,held.Signature)!=1 || this.stockCount(stock,held.Signature)!=0)
            throw "MARKET_VISIBILITY_QA_GUEST_PURCHASE:"+result+":"+this.m.Purchase.m.Reason;
        this.m.Purchased=true;
        this.logInfo("COOP_MARKET_QA_TRANSFER_CONFIRMED role="+_root.coopNativeLocalPartyId()+" sameTown=1 listingBefore=1 listingAfter=0 bought=1");
    },

    function update(_root,_worldState)
    {
        if (this.m.Done || !_worldState.coopLivePreviewWorld(_root) ||
            _root.coopNativePeerLink() != "LIVE" || !_worldState.isVisible() ||
            _worldState.isInLoadingScreen() || _worldState.getMenuStack().hasBacksteps()) return;
        local role=_root.coopNativeLocalPartyId(), now=this.Time.getRealTimeF();
        if (this.m.AppQA && !this.m.Armed)
        {
            if (!("coopNativeArmApplicationLaneQA" in _root) ||
                _root.coopNativeArmApplicationLaneQA("BB-COOP-APPLICATION-LANE-QA-1") != "READY")
                throw "MARKET_VISIBILITY_QA_APPLICATION_NOT_ARMED";
            this.m.Armed=true;
            this.logInfo("COOP_MARKET_QA_APPLICATION_ARMED role="+role);
        }
        if (this.m.At == null) this.m.At=now;
        if (now-this.m.At > 28.0) throw "MARKET_VISIBILITY_QA_TIMEOUT";
        if (role == this.m.Seller)
        {
            if (this.m.Body == null)
            {
                local market=this.locate(this.World);
                if (market == null) throw "MARKET_VISIBILITY_QA_NO_HOST_TOWN";
                this.m.Body=this.sell(_worldState,market,_root);
            }
            if (this.m.Rev == null)
            {
                local q=this.publishDown(_root,this.m.Body);
                if (q.find("QUEUED:") == 0) this.m.Rev=q.slice(7);
                return;
            }
            if (this.ackDown(_root) != this.m.Rev && this.m.GrantRev == null) return;
            if (this.m.Share) this.hostGrant(_root);
            else this.m.Done=true;
            return;
        }
        if (this.m.Share && this.m.Seen)
        {
            this.guestPurchase(_root,_worldState);
            return;
        }
        local data=this.readDown(_root);
        if (data == "UNAVAILABLE") return;
        local f=this.new("scripts/coop_encounter_snapshot").pieces(data,59);
        if (f.len() != 6 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "MARKET_QA1" ||
            f[3] != "seed="+_root.coopNativeSessionSeed() || f[4].find("town=") != 0 ||
            f[5] != "item="+this.m.Kind.Signature) throw "MARKET_VISIBILITY_QA_BAD_WITNESS";
        local p=this.new("scripts/coop_world_sync").parsePair(f[4].slice(5));
        if (p == null) throw "MARKET_VISIBILITY_QA_BAD_TOWN";
        local market=this.locate(this.World,p.X,p.Y);
        if (market == null || market.Shop.getStash() == null) throw "MARKET_VISIBILITY_QA_NO_PEER_SHOP";
        local found=this.stockCount(market.Shop.getStash(),f[5].slice(5));
        this.logInfo("COOP_MARKET_VISIBILITY_QA_PEER role="+role+" sameTown=1 listing="+found);
        if (this.m.Share)
        {
            if (found != 0 || !this.World.Assets.getStash().hasEmptySlot())
                throw "MARKET_VISIBILITY_QA_BAD_PEER_STAGING";
            this.m.Held={Market=market,Signature=f[5].slice(5)};
            this.m.Seen=true;
        }
        else this.m.Done=true;
    }
};
