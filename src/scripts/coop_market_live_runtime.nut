// Engine-facing market adapter. Native sale and purchase remain inside the
// stock callbacks; the panel and transport never touch either wallet alone.
this.coop_market_live_runtime <- {
    m={Root=null,World=null,Mux=null,Role=null,Seed=null,Wire=null,Codec=null,
        Escrow=null,View=null,Host=null,Guest=null,Purchase=null,Pin=null,
        Sales=null,Sale=0,Next=0.0,PendingDisplay=null,Stopped=false,Checkpoint=0,ResumeCounter=0},
    function start(_root,_world,_mux,_resume=null)
    {
        local m=this.m;
        if(m.Root!=null || _world==null || !_mux.ready()) return false;
        local role=_root.coopNativeLocalPartyId(), seed=_root.coopNativeSessionSeed(), self=this;
        local w=this.new("scripts/coop_market_live_wire"),
              codec=this.new("scripts/coop_market_item_codec"),
              escrow=this.new("scripts/coop_market_seller_escrow"),
              view=this.new("scripts/coop_market_live_view"),
              buy=this.new("scripts/coop_market_native_purchase");
        if(!codec.configure(function(path){return this.new(path);}.bindenv(this)) ||
           !escrow.arm(role,codec) || !buy.armLive(function(){return _mux.ready();})) return false;
        m.Root=_root;m.World=_world;m.Mux=_mux;m.Role=role;m.Seed=seed;m.Codec=codec;
        m.Wire=w;m.Escrow=escrow;m.View=view;m.Purchase=buy;m.Sales=[];
        local env={
            placement=function(){local p=self.scope();return p==null ? null:{X=p.X,Y=p.Y};},
            isInTown=function(r,x,y){return self.isInTown(r,x,y);},
            canonical=function(b){local o=codec.build(b);return o!=null && codec.encode(o)==b;},
            reserveSeller=function(s,t,b,r,n){return escrow.reserve(s,t,b,r,n);},
            finalizeSeller=function(s,r,n,d){return escrow.settle(s,r,n,d);},
            settleSeller=function(s,t,b,n,d){return escrow.hostDisposition(s,t,b,n,d);},
            send=function(doc){return _mux.publish("m",doc);},
            acked=function(){return _mux.acked("m");},
            applyNative=function(v){return self.apply(v);},
            present=function(v){return self.present(v);},
            outcome=function(t,result){view.settle(t,result);self.render();}
        };
        local ledger=this.new("scripts/coop_market_resale");
        if(_resume!=null && !this.restoreChecked(_resume,ledger,env.canonical))
        {m.Stopped=true;return false;}
        if(role=="party_A")
        {
            m.Host=this.new("scripts/coop_market_live_host");
            local hostEnv=clone env;
            hostEnv.send=function(doc){return _mux.publish("m",doc)!=null;};
            if(!m.Host.setup(seed,w,ledger,hostEnv)) return false;
        }
        else
        {
            m.Guest=this.new("scripts/coop_market_live_guest");
            if(!m.Guest.setup(seed,w,env)) return false;
            m.Guest.m.Counter=m.ResumeCounter;
        }
        return view.attach(codec,function(){return self.scope();},function(t,id,b){
            if(m.Guest!=null) return m.Guest.requestFromUI(t,id,b);
            local r=m.Host.localBuyFromUI(t,id,b);
            if(r==null) return null;
            m.PendingDisplay=r;
            return r.Token;
        });
    },
    function restoreChecked(_resume,_ledger,_canonical)
    {
        local m=this.m, flags=m.World.Statistics.getFlags();
        if(typeof _resume!="table" || !m.Wire.exact(_resume,["Role","Seed","Seq","Flags","Verified"]) ||
            _resume.Role!=m.Role || _resume.Seed!=m.Seed || _resume.Flags!=flags ||
            typeof _resume.Verified!="function" || _resume.Verified()!=true ||
            !m.Wire.serial(_resume.Seq)) return false;
        local expected="MCK1;"+m.Seed+";"+m.Role+";"+_resume.Seq;
        if(!flags.has("BBCoopMarketCheckpoint1") || flags.get("BBCoopMarketCheckpoint1")!=expected ||
            !flags.has("BBCoopMarketEscrow1")) return false;
        if(!flags.has("BBCoopMarketCounter1")) return false;
        local count=m.Wire.number(flags.get("BBCoopMarketCounter1"),"2147483647",true);
        if(count==null) return false;
        m.ResumeCounter=count;
        local ec=this.new("scripts/coop_market_escrow_storage");
        local rows=ec.parse(m.Seed,m.Role,flags.get("BBCoopMarketEscrow1"),m.Wire,_ledger);
        if(rows==null) return false;
        if(m.Role=="party_A")
        {
            local catalog=this.new("scripts/coop_market_ledger_storage");
            if(!flags.has("BBCoopMarketLedger1")) return false;
            local v=catalog.parse(m.Seed,flags.get("BBCoopMarketLedger1"),m.Wire,_ledger);
            if(v==null || !_ledger.restoreCheckpoint(m.Seed,v,_canonical)) return false;
        }
        local self=this;
        if(!m.Escrow.restoreCheckpoint(m.Role,rows,m.Wire,function(t){return self.stockAt(t);})) return false;
        foreach(row in rows) if(row.Sale>m.Sale)m.Sale=row.Sale;
        m.Checkpoint=_resume.Seq;
        return true;
    },
    function stockAt(_town)
    {
        foreach(t in this.m.World.EntityManager.getSettlements())
        {
            if(t==null || t.getTile()==null) continue;
            local q=t.getTile().Coords;
            if(q.X+","+q.Y!=_town) continue;
            local b=t.getBuilding("building.marketplace");
            return b==null ? null:b.getStash();
        }
        return null;
    },
    // Caller has independently verified the paired frontier and still owns
    // both prior saves. This only records the real engine flags in the new
    // candidate. The game + a separate readback must prove persistence.
    function recordCheckpoint(_seq,_gate)
    {
        local m=this.m, flags=m.World.Statistics.getFlags();
        if(m.Stopped || !m.Wire.serial(_seq) || _seq<=m.Checkpoint || !m.Mux.ready() ||
            typeof _gate!="function" || _gate(m.Seed,m.Role,_seq,flags)!=true ||
            m.PendingDisplay!=null || m.Sales.len()!=0 ||
            m.Host!=null && (m.Host.m.Pending!=null || m.Host.m.Reply!=null || m.Host.m.Frozen) ||
            m.Guest!=null && (m.Guest.m.Pending!=null || m.Guest.m.Frozen)) return false;
        local ledger=m.Host!=null ? m.Host.m.Ledger:this.new("scripts/coop_market_resale");
        local escrowRows=m.Escrow.checkpoint(m.Role), escrowCodec=this.new("scripts/coop_market_escrow_storage");
        local escrow=escrowCodec.encode(m.Seed,m.Role,escrowRows,m.Wire,ledger), stock=null;
        if(escrow==null) return false;
        if(m.Host!=null)
        {
            local wire=this.new("scripts/coop_market_ledger_storage");
            stock=wire.encode(ledger.checkpoint(m.Seed),m.Wire,ledger);
            if(stock==null) return false;
        }
        local stamp="MCK1;"+m.Seed+";"+m.Role+";"+_seq;
        m.Checkpoint=_seq;
        try
        {
            if(stock!=null) flags.set("BBCoopMarketLedger1",stock);
            flags.set("BBCoopMarketEscrow1",escrow);
            local counter=(m.Guest==null ? 0:m.Guest.m.Counter).tostring();
            flags.set("BBCoopMarketCounter1",counter);
            flags.set("BBCoopMarketCheckpoint1",stamp);
            if(flags.get("BBCoopMarketEscrow1")==escrow && flags.get("BBCoopMarketCheckpoint1")==stamp &&
                flags.get("BBCoopMarketCounter1")==counter &&
                (stock==null || flags.get("BBCoopMarketLedger1")==stock)) return true;
        }
        catch(_){}
        m.Stopped=true;
        return false;
    },
    function scope()
    {
        local m=this.m,p=m.Pin;
        if(p==null || m.Stopped || !m.Mux.ready()) return null;
        local town=m.World.State.getCurrentTown();
        if(town==null || town.getID()!=p.ID || p.Screen.getShop()!=p.Shop ||
           town.getBuilding("building.marketplace")!=p.Shop) return null;
        return p;
    },
    function isInTown(_role,_x,_y)
    {
        local m=this.m;
        if(_role==m.Role)
        {
            local p=this.scope();
            return p!=null && p.X==_x && p.Y==_y;
        }
        if(_role!="party_B" || m.Role!="party_A") return false;
        local doc=m.Root.coopNativeWorldSnapshot(), pair=this.World.getTile(_x,_y);
        if(pair==null || typeof doc!="string" || doc.find("W1;seq=")!=0) return false;
        if(doc.find(";B="+_x+","+_y+";")!=null) return true;
        // A stock settlement can be opened from an adjacent map tile.
        for(local i=0;i<6;++i)
        {
            if(!pair.hasNextTile(i)) continue;
            local t=pair.getNextTile(i);
            if(t!=null && doc.find(";B="+t.Coords.X+","+t.Coords.Y+";")!=null) return true;
        }
        return false;
    },
    function opened(_screen)
    {
        local m=this.m;
        if(m.Root==null || m.Stopped || _screen==null || !m.Mux.ready()) return null;
        local town=m.World.State.getCurrentTown(), shop=_screen.getShop();
        if(town==null || shop==null || town.getBuilding("building.marketplace")!=shop ||
           town.getTile()==null) return null;
        local q=town.getTile().Coords,key=q.X+","+q.Y;
        if(m.Pin!=null && (m.Pin.Screen!=_screen || m.Pin.Shop!=shop || m.Pin.Town!=key)) this.closed(m.Pin.Screen);
        m.Pin={Screen=_screen,Shop=shop,Town=key,ID=town.getID(),X=q.X,Y=q.Y,Live=true};
        if(m.Guest!=null && m.Guest.m.Pending==null) m.Guest.m.View=null;
        m.Next=0.0;
        return key;
    },
    function closed(_screen)
    {
        local m=this.m;
        if(m.Pin==null || _screen!=m.Pin.Screen) return;
        m.View.hide();
        m.Pin=null;
    },
    function render()
    {
        local m=this.m, p=this.scope();
        if(p==null) return;
        local rows=m.View.rows();
        if("coopRefreshStockRows" in p.Screen)
            p.Screen.coopRefreshStockRows();
        else if(rows!=null && p.Screen.m.JSHandle!=null)
            p.Screen.m.JSHandle.asyncCall("loadCoopMarketRows",rows);
    },
    function present(_data)
    {
        if(!this.m.View.replace(_data)) return false;
        this.render();
        return true;
    },
    function request(_screen,_rev,_id)
    {
        local m=this.m;
        if(this.scope()==null) return false;
        local token=m.View.requestFromUI(_screen,_rev,_id);
        if(token==null) return false;
        this.render();
        return true;
    },
    function observed(_screen,_stock,_object,_body)
    {
        local m=this.m,p=this.scope();
        if(p==null || p.Screen!=_screen || p.Shop.getStash()!=_stock || m.Sale>=2147483647 ||
            m.Sales.len()>=12) return false;
        local sale=++m.Sale;
        if(!m.Escrow.holdObservedSale(sale,p.Town,_stock,_object,_body)) return false;
        if(m.Role=="party_A")
        {
            if(m.Host.localSale(p.Town,sale,_body)==null)
                return m.Escrow.putBackUnpublished(sale);
            return m.Escrow.markPublished(sale);
        }
        local v={X=p.X,Y=p.Y,Sale=sale,Count=1,Item=_body};
        local doc=m.Wire.encode("SALE",m.Seed,"party_B","party_A",v);
        if(doc==null) return m.Escrow.putBackUnpublished(sale);
        m.Sales.push({ID=sale,Doc=doc});
        return true;
    },
    function apply(_v)
    {
        local m=this.m,p=this.scope();
        if(p==null || p.X!=_v.X || p.Y!=_v.Y) return "VERIFIED_NO_WRITE";
        local preview=m.Codec.build(_v.Item);
        if(preview==null) return "VERIFIED_NO_WRITE";
        local cash=preview.getBuyPrice(), screen=p.Screen,self=this,
            stock=p.Shop.getStash(), player=m.World.Assets.getStash();
        if(cash<1 || cash!=cash.tointeger()) return "VERIFIED_NO_WRITE";
        local shape=null;
        local status=m.Purchase.apply({Token=m.Seed+":"+_v.Seller+":"+_v.Request,Town=p.ID,
                Body=_v.Item,Quote=cash.tointeger()},
            function(){local q=self.scope();return q!=p ? null:{Town=p.ID,Stock=stock,Player=player};},
            m.Codec,function(){return m.World.Assets.getMoney();},
            function(i){
                shape=screen.coopStockShopSwap([i,"world-town-screen-shop-dialog-module.shop",
                    null,"world-town-screen-shop-dialog-module.stash"]);
                return shape;
            });
        if(status=="COMMITTED" && shape!=null && screen.m.JSHandle!=null && this.scope()==p)
        {
            if("coopRefreshStockRows" in screen) screen.coopRefreshStockRows(shape);
            else screen.m.JSHandle.asyncCall("loadFromData",shape);
        }
        return status;
    },
    function tick()
    {
        local m=this.m;
        if(m.Root==null || m.Stopped) return;
        if(!m.Mux.ready())
        {
            if(m.Host!=null) m.Host.linkLost(); else m.Guest.linkLost();
            m.Stopped=true;
            if(m.Pin!=null) this.closed(m.Pin.Screen);
            return;
        }
        if(m.Host!=null)
        {
            if(m.Host.m.Reply!=null && !m.Host.flush()) return;
            if(m.PendingDisplay!=null)
            {
                m.View.settle(m.PendingDisplay.Token,m.PendingDisplay.Outcome);
                m.PendingDisplay=null;this.render();
            }
            local msg=m.Mux.take("m");
            if(msg!="UNAVAILABLE") m.Host.receive(msg);
            local p=this.scope();
            if(p!=null)
            {
                local rows=m.Host.localRows(p.Town);
                if(rows!=null) this.present(rows);
            }
            return;
        }
        local msg=m.Mux.take("m");
        if(msg!="UNAVAILABLE") m.Guest.receive(msg);
        m.Guest.tick();
        if(m.Guest.m.Pending!=null) return;
        if(m.Sales.len()>0)
        {
            local q=m.Sales[0];
            if(m.Mux.publish("m",q.Doc)!=null)
            {
                if(!m.Escrow.markPublished(q.ID)){m.Stopped=true;return;}
                m.Sales.remove(0);
            }
            return;
        }
        local at=this.Time.getRealTimeF();
        if(at>=m.Next){m.Next=at+1.0;m.Guest.query();}
    }
};
