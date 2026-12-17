// Explicitly isolated exercise of the ordinary shop and partner-goods panel
// callbacks, one listing each way. Never an installer module.
this.coop_market_menu_live_probe <- {
    m={At=null,Stage=0,Town=null,Shop=null,BodyA="MR1,4,1000,3",BodyB="MR1,5,17250,-1",
        BaseA=null,BaseB=null,PriceA=null,PriceB=null,SeenA=false,SeenB=false,Settled=false,KeepLedger=false,Anchor=null,BodyC="MR1,4,1000,4",Saved=false},
    function start(_world,_keepLedger=false)
    {
        if(this.m.At!=null) return false;
        foreach(t in _world.EntityManager.getSettlements())
        {
            if(t==null || !t.isEnterable() || t.getTile()==null) continue;
            local shop=t.getBuilding("building.marketplace");
            if(shop==null || shop.getStash()==null) continue;
            this.m.Town=t;this.m.Shop=shop;this.m.At=this.Time.getRealTimeF();
            this.m.KeepLedger=_keepLedger;
            local tile=_world.State.getPlayer().getTile();
            this.m.Anchor={X=tile.Coords.X,Y=tile.Coords.Y};
            return true;
        }
        return false;
    },
    function sell(_market,_screen,_path,_hp,_ammo,_body)
    {
        local a=this.World.Assets, stash=a.getStash(), coins=a.getMoney();
        local o=this.new("scripts/items/"+_path);
        o.setCondition(_hp);
        if(_ammo>=0) o.setAmmo(_ammo);
        if(_market.m.Codec.encode(o)!=_body || !stash.hasEmptySlot())
            throw "COOP_LIVE_MARKET_MENU_QA_SALE_ITEM";
        local idx=stash.add(o), value=o.getSellPrice();
        if(idx==null || value<=0) throw "COOP_LIVE_MARKET_MENU_QA_SALE_VALUE";
        local response=_screen.onSwapItem([idx,"world-town-screen-shop-dialog-module.stash",null,
            "world-town-screen-shop-dialog-module.shop"]);
        if(response==null || response.Result!=0 || a.getMoney()!=coins+value ||
            _market.m.Escrow.index(_screen.getShop().getStash(),o).Count!=0 ||
            _market.m.Escrow.index(stash,o).Count!=0)
            throw "COOP_LIVE_MARKET_MENU_QA_STOCK_SALE";
        return a.getMoney();
    },
    function select(_screen,_market,_id)
    {
        local view=_market.m.View.rows();
        if(view==null || view.Pending) return null;
        foreach(r in view.Rows)
        {
            if(r.ID!=_id) continue;
            if("coopDecorateStockRows" in _screen)
            {
                local marketUI=_screen.m.CoopRows;
                if(marketUI==null || !(r.ID in marketUI.ByID)) throw "COOP_AUTHORED_MARKET_QA_ROW_MISSING";
                local i=marketUI.ByID[r.ID];
                if(!(i in marketUI.Active)) throw "COOP_AUTHORED_MARKET_QA_ROW_NOT_CLICKABLE";
                _screen.onSwapItem([i,"world-town-screen-shop-dialog-module.shop",null,
                    "world-town-screen-shop-dialog-module.stash"]);
                if(_market.m.View.m.Pending==null) throw "COOP_AUTHORED_MARKET_QA_REJECT";
            }
            else
            {
                local answer=_screen.onCoopMarketPurchase([view.Revision,r.ID]);
                if(answer==null || !answer.Accepted) throw "COOP_LIVE_MARKET_MENU_QA_PANEL";
            }
            return r.Price;
        }
        return null;
    },
    function count(_m,_body)
    {
        local n=0;
        foreach(o in this.World.Assets.getStash().getItems())
            if(o!=null && _m.m.Codec.encode(o)==_body) ++n;
        return n;
    },
    function saveWithUnbought(_root,_world,_menu,_mkt,_screen,_assets)
    {
        local p=this.m, role=_root.coopNativeLocalPartyId();
        if(this.Time.getRealTimeF()-p.At>90.0) throw "COOP_LIVE_MARKET_MENU_QA_LEDGER_TIMEOUT";
        if(p.Stage==4)
        {
            if(role=="party_A")
            {
                if(_mkt.scope()==null) throw "COOP_LIVE_MARKET_MENU_QA_LEDGER_SCOPE";
                this.sell(_mkt,_screen,"ammo/quiver_of_bolts",1.0,4,p.BodyC);
            }
            else
            {
                local view=_mkt.m.View.rows();
                if(view==null) return;
                local found=false;
                foreach(r in view.Rows) if(r.ID=="party_A:2") found=true;
                if(!found) return;
            }
            p.Stage=5;
            return;
        }
        if(p.Stage==5)
        {
            if(_menu.isAnimating()) return;
            if(_menu.isVisible()) _world.town_screen_main_dialog_module_onLeaveButtonClicked();
            p.Stage=6;
            return;
        }
        if(_menu.isVisible() || _menu.isAnimating() || _world.getCurrentTown()!=null ||
            _world.getMenuStack().hasBacksteps()) return;
        if(p.Stage==6)
        {
            local tile=this.World.getTile(p.Anchor.X,p.Anchor.Y), player=_world.getPlayer();
            player.setPath(null);player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            if(_root.coopNativePublishPosition(p.Anchor.X+","+p.Anchor.Y)!="ACK") return;
            p.Stage=7;
            return;
        }
        local doc=_root.coopNativeWorldSnapshot();
        if(doc.find(";A=124,-4;")==null || doc.find(";B=122,-4;")==null) return;
        if(_mkt.m.Host!=null && _mkt.m.Host.m.Reply!=null) return;
        local flags=this.World.Statistics.getFlags();
        local frontier=flags.get("BBCoopScopedCheckpointFrontier");
        local fs=this.new("scripts/coop_market_live_wire").split(frontier,59);
        if(fs.len()<3 || fs[2].find("seq=")!=0) throw "COOP_LIVE_MARKET_MENU_QA_LEDGER_FRONTIER";
        local seq=fs[2].slice(4).tointeger(), self=this;
        // Test writes separate named copies only after both synchronized map
        // positions return to the already confirmed scout checkpoint.
        local gate=function(seed,selectedRole,n,worldFlags){
            return selectedRole==role && worldFlags==flags && n==seq &&
                seed==_root.coopNativeSessionSeed() && self.m.Settled;
        };
        if(!_mkt.recordCheckpoint(seq,gate)) throw "COOP_LIVE_MARKET_MENU_QA_LEDGER_CANDIDATE";
        local q=p.Town.getTile().Coords, audit=this.new("scripts/coop_market_checkpoint_receipt");
        local descriptor={Seed=_root.coopNativeSessionSeed(),Trade="982",X=q.X,Y=q.Y,
            Role=role,Buyer="party_B",Item=p.BodyA,Gold=_assets.getMoney().tointeger()};
        local row=audit.text(descriptor,_mkt.m.Codec);
        if(row==null || !audit.verify(row,descriptor,p.Shop.getStash(),_assets.getStash(),_assets.getMoney(),_mkt.m.Codec))
            throw "COOP_LIVE_MARKET_MENU_QA_LEDGER_ITEM";
        flags.set("BBCoopMarketReceiptQA",row);
        local key=q.X+","+q.Y;
        flags.set("BBCoopMarketUnboughtQA",key);
        local stem="bbcoop_qa_campaign_journey_"+(role=="party_A"?"A":"B")+"_market_qa";
        _world.saveCampaign(stem,stem);
        p.Saved=true;
        this.logInfo("COOP_MARKET_QA_SHADOW_WRITTEN role="+role+" "+row);
        this.logInfo("COOP_MARKET_LEDGER_QA_WRITTEN role="+role+" town="+key);
    },
    function tick(_root,_world)
    {
        local m=this.m,w=_world,r=_root.coopNativeLocalPartyId(),
            menu=w.m.WorldTownScreen, market=_root.CoopLiveMarketRuntime,
            screen=menu.getShopDialogModule(), assets=this.World.Assets, tile=m.Town.getTile();
        if(m.Settled)
        {
            if(m.KeepLedger && !m.Saved) this.saveWithUnbought(_root,w,menu,market,screen,assets);
            return;
        }
        if(this.Time.getRealTimeF()-m.At>65.0) throw "COOP_LIVE_MARKET_MENU_QA_TIMEOUT stage="+m.Stage;
        if(m.Stage==0)
        {
            if(w.getMenuStack().hasBacksteps()) return;
            local p=w.getPlayer();
            p.setPath(null);p.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            local c=tile.Coords;
            if(_root.coopNativePublishPosition(c.X+","+c.Y)!="ACK") return;
            if(!w.enterLocation(m.Town)) throw "COOP_LIVE_MARKET_MENU_QA_TOWN";
            m.Stage=1;return;
        }
        if(m.Stage==1)
        {
            if(!menu.isVisible() || menu.isAnimating()) return;
            if(w.getCurrentTown()==null || w.getCurrentTown().getID()!=m.Town.getID())
                throw "COOP_LIVE_MARKET_MENU_QA_WRONG_TOWN";
            screen.setShop(m.Shop);
            menu.showShopDialog();
            m.Stage=2;
            return;
        }
        if(market.scope()==null) return;
        if(r=="party_A")
        {
            if(m.Stage==2)
            {
                m.BaseA=this.sell(market,screen,"ammo/quiver_of_bolts",1.0,3,m.BodyA);
                m.Stage=3;return;
            }
            if(m.Stage==3)
            {
                if(market.m.Escrow.m.Entries[1].State!="SOLD") return;
                m.PriceB=this.select(screen,market,"party_B:1");
                if(m.PriceB==null) return;
                m.Stage=4;return;
            }
            if(market.m.View.m.Pending!=null) return;
            if(assets.getMoney()!=m.BaseA-m.PriceB || this.count(market,m.BodyA)!=0 || this.count(market,m.BodyB)!=1)
                throw "COOP_LIVE_MARKET_MENU_QA_HOST_BALANCE";
        }
        else
        {
            if(m.Stage==2)
            {
                m.BaseB=assets.getMoney();m.PriceA=this.select(screen,market,"party_A:1");
                if(m.PriceA==null) return;
                m.Stage=3;return;
            }
            if(m.Stage==3)
            {
                if(market.m.Guest.m.Pending!=null) return;
                if(assets.getMoney()!=m.BaseB-m.PriceA || this.count(market,m.BodyA)!=1)
                    throw "COOP_LIVE_MARKET_MENU_QA_GUEST_PURCHASE";
                m.BaseB=this.sell(market,screen,"armor/ragged_surcoat",17.25,-1,m.BodyB);
                m.Stage=4;return;
            }
            if(market.m.Escrow.m.Entries[1].State!="SOLD") return;
            if(assets.getMoney()!=m.BaseB || this.count(market,m.BodyA)!=1 || this.count(market,m.BodyB)!=0)
                throw "COOP_LIVE_MARKET_MENU_QA_GUEST_BALANCE";
        }
        m.Settled=true;
        this.logInfo("COOP_LIVE_MARKET_MENU_QA_TRADE role="+r+" bothDirections=1 exactStock=1 wallet=1");
    }
};
