// Isolated stock shop cross-client probe. Does not replicate items or change the real game.
this.coop_market_stock_probe <- {
    m={At=null, Body=null, Rev=null, Done=false, Share=false, Held=null, Seen=false,
       Requested=false, Removed=false, GrantRev=null, Purchased=false, Acknowledged=false},

    function configure(_share)
    {
        if (typeof _share != "bool" || this.m.At != null) return false;
        this.m.Share=_share;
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
        return _item == null ? "" : _item.getID()+":"+(_item.m.Condition*1000).tointeger();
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
        local sold=this.new("scripts/items/weapons/militia_spear");
        // Distinct test-only condition lets both peers identify this exact
        // physical sale without relying on process-local instance IDs.
        sold.m.Condition=7.375;
        local signature=this.conditionKey(sold), before=this.World.Assets.getMoney();
        if (stock == null || stash == null || !stash.hasEmptySlot() || this.stockCount(stock,signature) != 0)
            throw "MARKET_VISIBILITY_QA_STAGING";
        local idx=stash.add(sold);
        if (idx == null) throw "MARKET_VISIBILITY_QA_SELL_TERMS";
        local screen=_worldState.getTownScreen().getShopDialogModule();
        _worldState.setLastEnteredTown(_market.Town);
        screen.setShop(_market.Shop);
        local paid=sold.getSellPrice();
        if (paid < 1) throw "MARKET_VISIBILITY_QA_SELL_TERMS";
        local result=screen.onSwapItem([idx,"world-town-screen-shop-dialog-module.stash",null,
            "world-town-screen-shop-dialog-module.shop"]);
        screen.setShop(null);
        _worldState.m.LastEnteredTown=null;
        if (result == null || result.Result != 0 || this.World.Assets.getMoney() != before+paid ||
            this.stockCount(stash,signature) != 0 || this.stockCount(stock,signature) != 1)
            throw "MARKET_VISIBILITY_QA_STOCK_SALE_FAILED";
        if (this.m.Share) this.m.Held={Market=_market,Item=sold,Signature=signature,Balance=before+paid};
        this.logInfo("COOP_MARKET_VISIBILITY_QA_SOLD role=party_A nativeStock=1 wallet=1");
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

    function hostGrant(_root)
    {
        if (this.m.GrantRev != null)
        {
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.GrantRev) return;
            local completed=_root.coopNativeTakeGuestTactical();
            if (completed == "UNAVAILABLE") return;
            if (completed != this.claimVote(_root,true) ||
                this.World.Assets.getMoney() != this.m.Held.Balance) throw "MARKET_VISIBILITY_QA_BAD_PURCHASE_ACK";
            this.m.Done=true;
            this.logInfo("COOP_MARKET_QA_TRANSFER_CONFIRMED role=party_A nativeStock=0 sellerPaidOnce=1");
            return;
        }
        local held=this.m.Held, stock=held.Market.Shop.getStash();
        if (!this.m.Removed)
        {
            local ask=_root.coopNativeTakeGuestTactical();
            if (ask == "UNAVAILABLE") return;
            if (ask != this.claimVote(_root,false) || this.stockCount(stock,held.Signature) != 1)
                throw "MARKET_VISIBILITY_QA_BAD_CLAIM";
            local at=null;
            foreach(i,item in stock.getItems()) if (item == held.Item) {at=i;break;}
            if (at == null || stock.removeByIndex(at) != held.Item || this.stockCount(stock,held.Signature) != 0)
                throw "MARKET_VISIBILITY_QA_HOST_REMOVAL";
            this.m.Removed=true;
        }
        local q=_root.coopNativePublishNpcEntityStream(this.grant(_root,held.Market,held.Signature));
        if (q.find("QUEUED:") == 0) this.m.GrantRev=q.slice(7);
    },

    function guestPurchase(_root,_worldState)
    {
        if (this.m.Purchased)
        {
            if (_root.coopNativePublishGuestTactical(this.claimVote(_root,true)) == "QUEUED")
                this.m.Done=true;
            return;
        }
        if (!this.m.Requested)
        {
            if (_root.coopNativePublishGuestTactical(this.claimVote(_root,false)) == "QUEUED") this.m.Requested=true;
            return;
        }
        local doc=_root.coopNativeNextNpcEntityStream();
        if (doc == "UNAVAILABLE") return;
        local held=this.m.Held, market=held.Market, stock=market.Shop.getStash(), stash=this.World.Assets.getStash();
        if (doc != this.grant(_root,market,held.Signature) || stash == null || !stash.hasEmptySlot() ||
            this.stockCount(stock,held.Signature) != 0 || this.stockCount(stash,held.Signature) != 0)
            throw "MARKET_VISIBILITY_QA_GUEST_PRECONDITION";
        // Exact fixture item; production uses a bounded local catalogue and
        // proceeds from a durable transaction, never a peer-provided path.
        local sold=this.new("scripts/items/weapons/militia_spear");
        sold.m.Condition=7.375;
        sold.setSold(true);
        local idx=stock.add(sold);
        if (idx == null || this.stockCount(stock,held.Signature) != 1)
            throw "MARKET_VISIBILITY_QA_GUEST_STOCK_INSERT";
        _worldState.setLastEnteredTown(market.Town);
        local screen=_worldState.getTownScreen().getShopDialogModule();
        screen.setShop(market.Shop);
        local price=sold.getBuyPrice(), before=this.World.Assets.getMoney();
        if (price < 1 || before < price) throw "MARKET_VISIBILITY_QA_GUEST_BUY_TERMS";
        local answer=screen.onSwapItem([idx,"world-town-screen-shop-dialog-module.shop",null,
            "world-town-screen-shop-dialog-module.stash"]);
        screen.setShop(null);
        _worldState.m.LastEnteredTown=null;
        if (answer == null || answer.Result != 0 || this.World.Assets.getMoney() != before-price ||
            this.stockCount(stash,held.Signature) != 1 || this.stockCount(stock,held.Signature) != 0)
            throw "MARKET_VISIBILITY_QA_GUEST_PURCHASE";
        this.m.Purchased=true;
        this.logInfo("COOP_MARKET_QA_TRANSFER_CONFIRMED role=party_B sameTown=1 listingBefore=1 listingAfter=0 bought=1");
    },

    function update(_root,_worldState)
    {
        if (this.m.Done || !_worldState.coopLivePreviewWorld(_root) ||
            _root.coopNativePeerLink() != "LIVE" || !_worldState.isVisible() ||
            _worldState.isInLoadingScreen() || _worldState.getMenuStack().hasBacksteps()) return;
        local role=_root.coopNativeLocalPartyId(), now=this.Time.getRealTimeF();
        if (this.m.At == null) this.m.At=now;
        if (now-this.m.At > 28.0) throw "MARKET_VISIBILITY_QA_TIMEOUT";
        if (role == "party_A")
        {
            if (this.m.Body == null)
            {
                local market=this.locate(this.World);
                if (market == null) throw "MARKET_VISIBILITY_QA_NO_HOST_TOWN";
                this.m.Body=this.sell(_worldState,market,_root);
            }
            if (this.m.Rev == null)
            {
                local q=_root.coopNativePublishNpcEntityStream(this.m.Body);
                if (q.find("QUEUED:") == 0) this.m.Rev=q.slice(7);
                return;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.Rev && this.m.GrantRev == null) return;
            if (this.m.Share) this.hostGrant(_root);
            else this.m.Done=true;
            return;
        }
        if (this.m.Share && this.m.Seen)
        {
            this.guestPurchase(_root,_worldState);
            return;
        }
        local data=_root.coopNativeNextNpcEntityStream();
        if (data == "UNAVAILABLE") return;
        local f=this.new("scripts/coop_encounter_snapshot").pieces(data,59);
        if (f.len() != 6 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "MARKET_QA1" ||
            f[3] != "seed="+_root.coopNativeSessionSeed() || f[4].find("town=") != 0 ||
            f[5] != "item=weapon.militia_spear:7375") throw "MARKET_VISIBILITY_QA_BAD_WITNESS";
        local p=this.new("scripts/coop_world_sync").parsePair(f[4].slice(5));
        if (p == null) throw "MARKET_VISIBILITY_QA_BAD_TOWN";
        local market=this.locate(this.World,p.X,p.Y);
        if (market == null || market.Shop.getStash() == null) throw "MARKET_VISIBILITY_QA_NO_PEER_SHOP";
        local found=this.stockCount(market.Shop.getStash(),f[5].slice(5));
        this.logInfo("COOP_MARKET_VISIBILITY_QA_PEER role=party_B sameTown=1 listing="+found);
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
