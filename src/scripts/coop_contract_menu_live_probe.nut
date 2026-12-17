// Isolated controller exercise. All button dispatch goes through the staged
// stock event callback. Never put this module in the installer.
this.coop_contract_menu_live_probe <- {
    m={Stage=0,Offer=null,Town=null,At=null,Key=null,Last=null,Actions=0,SeenInvite=false,SeenShared=false,Done=null},
    function start(_world,_key)
    {
        if(this.m.At!=null || typeof _key!="string") return false;
        local helper=this.new("scripts/coop_shared_bandit_bootstrap_qa");
        helper.m.World=_world;
        helper.m.Policy=this.new("scripts/coop_shared_bandit_contract");
        this.m.Offer=helper.findOffer(_key);
        if(this.m.Offer==null) return false;
        this.m.At=this.Time.getRealTimeF();this.m.Key=_key;
        this.m.Town=this.m.Offer.getHome().get();
        return true;
    },
    function tick(_root,_world)
    {
        local p=this.m,w=_world,view=_root.CoopLiveContractView,control=view.m.Control;
        if(p.Stage==5) return;
        if(this.Time.getRealTimeF()-p.At>55.0) throw "COOP_LIVE_CONTRACT_MENU_QA_TIMEOUT stage="+p.Stage;
        local s=w.getEventScreen(), town=w.m.WorldTownScreen,role=_root.coopNativeLocalPartyId(),
            offer=p.Offer, mgr=this.World.Contracts;
        if(p.Stage==0)
        {
            if(w.getMenuStack().hasBacksteps()) return;
            local tile=p.Town.getTile(), player=w.getPlayer();
            player.setPath(null);player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            if(!w.enterLocation(p.Town)) throw "COOP_LIVE_CONTRACT_MENU_QA_TOWN";
            p.Stage=1;return;
        }
        if(p.Stage==1)
        {
            if(!town.isVisible() || town.isAnimating() || s.isVisible() || s.isAnimating()) return;
            if(w.getCurrentTown()==null || w.getCurrentTown().getID()!=p.Town.getID())
                throw "COOP_LIVE_CONTRACT_MENU_QA_WRONG_TOWN";
            p.Stage=2;town.onContractClicked(offer.getID());return;
        }
        if(p.Stage==2)
        {
            if(!s.isVisible() || s.isAnimating() || offer.m.ActiveScreen==null) return;
            if(mgr.m.LastShown!=offer || mgr.getActiveContract()!=null)
                throw "COOP_LIVE_CONTRACT_MENU_QA_WRONG_OFFER";
            local name=offer.m.ActiveScreen.ID;
            if(name!="Overview")
            {
                if(["Intro","Task","TaskSouthern","Negotiation"].find(name)==null || p.Actions>=5)
                    throw "COOP_LIVE_CONTRACT_MENU_QA_NEGOTIATION";
                if(p.Last!=name){p.Last=name;++p.Actions;s.onButtonPressed(0);}
                return;
            }
            p.Stage=3;
        }
        if(p.Stage==3)
        {
            if(!s.isVisible() || s.isAnimating() || offer.m.ActiveScreen.ID!="Overview") return;
            if(role=="party_B" && control.m.Stage!="CHOOSE") return;
            local data=s.convertEventToUIData(offer), bind=view.m.Bound;
            if(bind==null || bind.Contract!=offer || bind.Screen!=s ||
                bind.Action!=(role=="party_A" ? "Invite":"Select"))
            {
                local candidate=view.candidate(s,offer), detail=candidate==null?"none":candidate,
                    policy=control.policy(), site=policy.destination(offer), home=policy.homeTile(offer),
                    model=this.new("scripts/coop_location_encounter_plan");
                local reason=site==null ? "nosite" : ("alive="+site.isAlive()+" dest="+site.isDestructible()+
                    " tile="+(site.getTile()!=null)+" event="+site.getFlags().get("IsEventLocation")+
                    " death="+("OnDestroyed" in site.m && site.m.OnDestroyed != null)+
                    " combat="+("OnCombatWithPlayerCallback" in site.m && site.m.OnCombatWithPlayerCallback != null)+
                    " kind="+model.kind(site)+" scene="+(model.scene(site,model.kind(site))!=null));
                throw "COOP_LIVE_CONTRACT_MENU_QA_PRIMARY_BUTTON candidate="+detail+
                    " contract="+s.m.IsContract+" stage="+control.m.Stage+" active="+offer.getActiveState().ID+
                    " valid="+offer.isValid()+" type="+policy.stockType(offer)+" home="+(home!=null)+
                    " same="+(mgr.m.LastShown==offer)+" ready="+(mgr.getActiveContract()==null)+" "+reason;
            }
            local found=false;
            foreach(b in data.buttons) if(b.id==bind.ID && b.text==view.m.Labels[bind.Action]) found=true;
            if(!found) throw "COOP_LIVE_CONTRACT_MENU_QA_NOT_RENDERED";
            p.SeenInvite=true;p.Stage=4;
            s.onButtonPressed(bind.ID);
            return;
        }
        if(!p.SeenShared)
        {
            if(control.m.Stage!="CHOOSE" || !s.isVisible() || s.isAnimating()) return;
            local data=s.convertEventToUIData(offer), bind=control.m.Overlay.m.Binding;
            if(bind==null || bind.Screen!=s || control.m.Proposal.Key!=p.Key)
                throw "COOP_LIVE_CONTRACT_MENU_QA_SHARED_BUTTON";
            local found=false, stock=false;
            foreach(b in data.buttons)
            {
                if(b.id==bind.Id && b.text==view.m.Labels.Accept) found=true;
                if(b.id==0) stock=true;
            }
            if(!found || !stock) throw "COOP_LIVE_CONTRACT_MENU_QA_MISSING_OPTION";
            p.SeenShared=true;
            s.onButtonPressed(bind.Id);
            return;
        }
        if(control.m.Stage=="CLOSED") throw "COOP_LIVE_CONTRACT_MENU_QA_CLOSED";
        if(control.m.Stage!="READY") return;
        if(!p.SeenInvite || !p.SeenShared || mgr.getActiveContract()!=offer ||
            offer.getActiveState().ID!="Running" || control.m.Proposal.Key!=p.Key)
            throw "COOP_LIVE_CONTRACT_MENU_QA_NOT_ACTIVE";
        p.Done=mgr.getContractsDone();
        p.Stage=5;
        this.logInfo("COOP_LIVE_CONTRACT_MENU_QA_ACTIVE role="+role+" objective="+p.Key);
    }
};
