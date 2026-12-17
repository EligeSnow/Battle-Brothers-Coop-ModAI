// Isolated test ONLY. Select and accept contracts through the stock API;
// no custom contract ID, payment, state advance or camp type is fabricated.
this.coop_stock_location_contract_qa <- {
    m={Contract=null, ID=0, Role=null, Site=null, TargetID=0, Home=null,
       AcceptedMoney=0, DoneCount=0, RaidMoney=null, Pay=null, PaidAt=null,
       OutcomeAt=null, WentHome=false, GuestSawRun=false, Finished=false},

    function destination(_contract)
    {
        if (_contract == null || !("Destination" in _contract.m)) return null;
        local ref=_contract.m.Destination;
        return ref == null || ref.isNull() ? null : ref.get();
    },

    function stockType(_c,_type)
    {
        return _c != null && _c.getType() == _type && _c.isValid();
    },

    function supportedSite(_site,_model)
    {
        local kind=_model.kind(_site);
        return (kind == "R" || kind == "C") && _model.scene(_site,kind) != null &&
            _site.isDestructible() && _site.getTile() != null &&
            !_site.getFlags().get("IsEventLocation") &&
            (!("OnDestroyed" in _site.m) || _site.m.OnDestroyed == null) &&
            (!("OnCombatWithPlayerCallback" in _site.m) || _site.m.OnCombatWithPlayerCallback == null);
    },

    function candidateTown(_town)
    {
        if (_town == null || !_town.isEnterable() || !_town.isDiscovered() || _town.isMilitary() ||
            !_town.isAlliedWithPlayer() || _town.getFactions().len() == 0) return null;
        local owner=this.World.FactionManager.getFaction(_town.getFactions()[0]);
        if (owner == null || owner.getSettlements().len() == 0 ||
            owner.getSettlements()[0].getID() != _town.getID()) return null;
        return owner;
    },

    function createOffer(_town,_faction,_which)
    {
        local employer=_faction.getRandomCharacter();
        if (employer == null) return null;
        local script=_which == "party_A" ? "scripts/contracts/contracts/drive_away_bandits_contract" :
            "scripts/contracts/contracts/deliver_item_contract";
        local c=this.new(script);
        c.setFaction(_faction.getID());
        c.setEmployerID(employer.getID());
        c.setHome(_town);
        c.setOrigin(_town);
        // Courier chooses a destination in setup(); brigands do it in start().
        if (_which == "party_B") c.setup();
        if (!c.isValid()) return null;
        this.World.Contracts.addContract(c);
        return c;
    },

    function hostOffer()
    {
        local model=this.new("scripts/coop_location_encounter_plan");
        local bandits=this.World.FactionManager.getFactionOfType(this.Const.FactionType.Bandits);
        if (bandits == null || this.World.Assets.getBusinessReputation() >= 500) return null;
        foreach (c in this.World.Contracts.getOpenContracts())
        {
            if (!this.stockType(c,"contract.drive_away_bandits")) continue;
            local home=c.getHome();
            if (home == null || home.isNull()) continue;
            local site=c.isStarted() ? this.destination(c) : bandits.getNearestSettlement(home.getTile());
            if (this.supportedSite(site,model)) return {Contract=c,Site=site};
        }
        // The procedural world is real, but may not have rolled this offer.
        // Generate the unmodified stock contract for a real employer whose
        // actual nearest brigand site is supported; prefer ruins over camps.
        local candidate=null;
        foreach (town in this.World.EntityManager.getSettlements())
        {
            if (town == null || town.getTile() == null) continue;
            local f=this.candidateTown(town);
            if (f == null) continue;
            local site=bandits.getNearestSettlement(town.getTile());
            if (!this.supportedSite(site,model)) continue;
            candidate={Town=town,Faction=f,Site=site};
            if (model.kind(site) == "R") break;
        }
        if (candidate == null) return null;
        local c=this.createOffer(candidate.Town,candidate.Faction,"party_A");
        return c == null ? null : {Contract=c,Site=candidate.Site};
    },

    function guestDestinationSafe(_c,_raidTile)
    {
        local dest=this.destination(_c), player=this.World.State.getPlayer();
        if (dest == null || dest.getTile() == null || _raidTile == null ||
            player == null || player.getTile() == null) return false;
        // Avoid completing the separate courier contract because the fixture
        // places the allies at the siege rather than by their ordinary route.
        return dest.getTile().getDistanceTo(_raidTile) > 3 &&
            dest.getTile().getDistanceTo(player.getTile()) > 3;
    },

    function guestOffer(_raidTile)
    {
        foreach (c in this.World.Contracts.getOpenContracts())
            if (this.stockType(c,"contract.deliver_item") && this.guestDestinationSafe(c,_raidTile)) return c;
        foreach (town in this.World.EntityManager.getSettlements())
        {
            if (town == null || town.getTile() == null) continue;
            local f=this.candidateTown(town);
            if (f == null) continue;
            local c=this.createOffer(town,f,"party_B");
            if (c != null && this.guestDestinationSafe(c,_raidTile)) return c;
        }
        return null;
    },

    function prepare(_role,_raidTile=null)
    {
        if (this.m.Contract != null || (_role != "party_A" && _role != "party_B")) return false;
        local manager=this.World.Contracts, existing=manager.getActiveContract(), selection=null;
        if (_role == "party_A")
        {
            if (existing != null) throw "STOCK_BANDIT_QA_ALREADY_ACTIVE";
            selection=this.hostOffer();
            if (selection == null) throw "STOCK_BANDIT_QA_NO_SUPPORTED_OFFER";
        }
        else
        {
            if (existing != null && !this.stockType(existing,"contract.deliver_item"))
                throw "STOCK_BANDIT_QA_UNEXPECTED_GUEST_CONTRACT";
            local c=existing == null ? this.guestOffer(_raidTile) : existing;
            if (!this.guestDestinationSafe(c,_raidTile)) throw "STOCK_BANDIT_QA_NO_GUEST_COURIER";
            selection={Contract=c,Site=this.destination(c)};
        }
        local c=selection.Contract;
        if (c == null || selection.Site == null) return false;
        local home=c.getHome();
        if (home == null || home.isNull()) throw "STOCK_BANDIT_QA_OFFER_WITHOUT_TOWN";
        this.m.Contract=c;
        this.m.ID=c.getID();
        this.m.Role=_role;
        this.m.Site=this.WeakTableRef(selection.Site);
        this.m.TargetID=selection.Site.getID();
        this.m.Home=home;
        this.m.AcceptedMoney=this.World.Assets.getMoney();
        this.m.DoneCount=manager.getContractsDone();
        this.m.Acceptance <- {Stage=existing == null ? 0 : 4, LastScreen=null, Clicked=0};
        return true;
    },

    function driveAcceptance(_world)
    {
        local a=this.m.Acceptance, c=this.m.Contract, town=this.m.Home.get();
        local widget=_world.m.WorldTownScreen, event=_world.getEventScreen();
        if (a.Stage == 5) return true;
        if (a.Stage == 0)
        {
            if (_world.getMenuStack().hasBacksteps()) return false;
            local tile=town.getTile(), player=_world.getPlayer();
            player.setPath(null);
            player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            if (!_world.enterLocation(town)) throw "STOCK_BANDIT_QA_OFFER_TOWN_ENTRY";
            a.Stage=1;
            this.logInfo("COOP_STOCK_BANDIT_QA_TOWN role="+this.m.Role);
            return false;
        }
        if (a.Stage == 1)
        {
            if (!widget.isVisible() || widget.isAnimating() || event.isVisible() || event.isAnimating()) return false;
            if (_world.getCurrentTown() == null || _world.getCurrentTown().getID() != town.getID())
                throw "STOCK_BANDIT_QA_UNEXPECTED_OFFER_TOWN";
            a.Stage=2;
            widget.onContractClicked(c.getID());
            return false;
        }
        if (a.Stage == 2)
        {
            if (event.isAnimating()) return false;
            if (this.World.Contracts.getActiveContract() == c)
            {
                if (event.isVisible() || widget.isAnimating() || !widget.isVisible()) return false;
                local actual=this.destination(c);
                if (c.getActiveState() == null || c.getActiveState().ID != "Running" ||
                    actual == null || actual.getID() != this.m.TargetID ||
                    this.World.Assets.getMoney() != this.m.AcceptedMoney+c.m.Payment.getInAdvance() ||
                    (this.m.Role == "party_A" && (c.m.Flags.get("IsRobberBaronPresent") ||
                        actual.getTroops().len() == 0))) throw "STOCK_BANDIT_QA_ACCEPTANCE_WITNESS";
                _world.town_screen_main_dialog_module_onLeaveButtonClicked();
                a.Stage=3;
                return false;
            }
            if (!event.isVisible() || c.m.ActiveScreen == null) return false;
            local screen=c.m.ActiveScreen, accepted=["Intro","Task","TaskSouthern","Negotiation","Overview"];
            if (screen.ID == a.LastScreen) return false;
            if (accepted.find(screen.ID) == null || screen.Options.len() == 0 || a.Clicked >= 6)
                throw "STOCK_BANDIT_QA_UNKNOWN_OFFER_SCREEN "+screen.ID;
            a.LastScreen=screen.ID;
            ++a.Clicked;
            event.onButtonPressed(0);
            return false;
        }
        if (a.Stage == 3 && (event.isVisible() || event.isAnimating() || widget.isVisible() || widget.isAnimating() ||
            _world.getCurrentTown() != null || _world.getMenuStack().hasBacksteps())) return false;
        local actual=this.destination(c);
        if (actual == null || this.World.Contracts.getActiveContract() != c || c.getID() != this.m.ID)
            throw "STOCK_BANDIT_QA_ACCEPTANCE_LOST";
        this.m.AcceptedMoney=this.World.Assets.getMoney();
        a.Stage=5;
        this.logInfo("COOP_STOCK_BANDIT_QA_ACCEPTED role="+this.m.Role+" contract="+this.m.ID+
            " type="+c.getType()+" target="+this.m.TargetID+" count="+actual.getTroops().len());
        return true;
    },
    function site() {return this.m.Site == null || this.m.Site.isNull() ? null : this.m.Site.get();}

    function beginOutcome(_scoped,_now)
    {
        if (_scoped == null || !("LocationResult" in _scoped) || !("Returned" in _scoped) ||
            !("Flow" in _scoped) || !_scoped.Flow.m.Applied || !_scoped.LocationResult.m.Used ||
            !("Checkpoint" in _scoped) || _scoped.Checkpoint == null || !_scoped.Checkpoint.Done) return false;
        if (this.m.OutcomeAt != null) return true;
        local t=_scoped.LocationResult.m.Ticket, flow=_scoped.Flow;
        if (t == null || t.Role != this.m.Role || t.Encounter != _scoped.Encounter ||
            t.Contract != (this.m.Role == "party_A" ? this.m.ID : null) ||
            (this.m.Role == "party_A" && t.Plan.Opponent != this.m.TargetID.tostring()) ||
            t.Plan.Site == null || (!t.Plan.Site.isNull() && t.Plan.Site.get().isAlive()) ||
            flow.m.Credit == null || !("Ticket" in flow.m.Credit))
            throw "STOCK_BANDIT_QA_WRONG_RETIRED_TARGET";
        local receipt=flow.m.Credit.Ticket;
        this.m.RaidMoney=receipt.before[0]+receipt.share[0];
        if (this.World.Assets.getMoney() != this.m.RaidMoney ||
            this.World.Contracts.getContractsDone() != this.m.DoneCount)
            throw "STOCK_BANDIT_QA_PREMATURE_CONTRACT_PAYMENT";
        this.m.OutcomeAt=_now;
        return true;
    },

    function checkGuest(_root,_now)
    {
        local c=this.World.Contracts.getActiveContract(), dest=this.destination(c);
        if (c != this.m.Contract || c.getID() != this.m.ID || c.getActiveState() == null ||
            c.getActiveState().ID != "Running" || dest == null || dest.getID() != this.m.TargetID ||
            this.World.Contracts.getContractsDone() != this.m.DoneCount ||
            this.World.Assets.getMoney() != this.m.RaidMoney)
            throw "STOCK_BANDIT_QA_GUEST_CONTRACT_OR_ADVANCE_CHANGED";
        local phase=_root.coopNativeWorldPauseState();
        if (phase == "RUNNING") this.m.GuestSawRun=true;
        // The host's explicit test barrier is sent only after the actual
        // employer button and stale-input check, not at victory/loot time.
        if (!this.m.GuestSawRun || phase != "PAUSED") return;
        this.m.Finished=true;
        this.logInfo("COOP_STOCK_BANDIT_QA_GUEST_UNCHANGED contract="+this.m.ID+
            " destination="+this.m.TargetID+" sharedLootOnly=1");
    },

    function checkHost(_world,_root,_now)
    {
        local c=this.m.Contract, manager=this.World.Contracts, current=manager.getActiveContract();
        local count=manager.getContractsDone(), money=this.World.Assets.getMoney();
        if (this.m.PaidAt != null)
        {
            if (current != null || count != this.m.DoneCount+1 || money != this.m.RaidMoney+this.m.Pay)
                throw "STOCK_BANDIT_QA_DUPLICATE_OR_WRONG_PAYOUT";
            local event=_world.getEventScreen();
            if (event.isVisible() || event.isAnimating() || _now-this.m.PaidAt < 2.0) return;
            // A stale event input after finishActiveContract must be a no-op.
            manager.processInput(0);
            if (manager.getActiveContract() != null || manager.getContractsDone() != count ||
                this.World.Assets.getMoney() != money) throw "STOCK_BANDIT_QA_STALE_INPUT_PAID";
            if (_root.coopNativeWorldPauseState() != "PAUSED" &&
                _root.coopNativeWorldController("pause") != "ACK") return;
            this.m.Finished=true;
            this.logInfo("COOP_STOCK_BANDIT_QA_PAID_ONCE contract="+this.m.ID+" crowns="+this.m.Pay);
            return;
        }
        if (current != c || c.getID() != this.m.ID || count != this.m.DoneCount ||
            money != this.m.RaidMoney || c.getActiveState() == null)
            throw "STOCK_BANDIT_QA_CONTRACT_LOST_BEFORE_TURN_IN";
        local event=_world.getEventScreen();
        if (event.isAnimating()) return;
        if (event.isVisible())
        {
            local screen=c.m.ActiveScreen;
            if (screen == null) return;
            if (screen.ID == "Survivors1" || screen.ID == "Volunteer1")
                event.onButtonPressed(1);
            else if (screen.ID == "Survivors3" || screen.ID == "Volunteer3")
                event.onButtonPressed(0);
            else if (screen.ID == "Success1")
            {
                if (!this.m.WentHome || c.getActiveState().ID != "Return" ||
                    !c.isPlayerAt(this.m.Home)) throw "STOCK_BANDIT_QA_NOT_AT_EMPLOYER";
                this.m.Pay=c.m.Payment.getOnCompletion();
                if (this.m.Pay <= 0) throw "STOCK_BANDIT_QA_NO_PAYMENT_TERMS";
                event.onButtonPressed(0);
                this.m.PaidAt=_now;
            }
            return;
        }
        if (_world.getMenuStack().hasBacksteps()) return;
        if (_root.coopNativeWorldPauseState() != "RUNNING")
        {
            _world.setNormalTime();
            return;
        }
        if (c.getActiveState().ID == "Running") return; // the stock fade/tick owns the transition
        if (c.getActiveState().ID != "Return" || this.site() != null && this.site().isAlive())
            throw "STOCK_BANDIT_QA_WRONG_RETURN_TRANSITION";
        if (!this.m.WentHome)
        {
            local tile=this.m.Home.getTile(), player=_world.getPlayer();
            player.setPath(null);
            player.setPos(this.createVec(tile.Pos.X,tile.Pos.Y));
            this.m.WentHome=true;
            this.logInfo("COOP_STOCK_BANDIT_QA_RETURN contract="+this.m.ID+" siteGone=1");
        }
    },

    function prepareResumedPayout(_role,_world)
    {
        if (this.m.Contract != null || (_role != "party_A" && _role != "party_B"))
            return false;
        local manager=this.World.Contracts, c=manager.getActiveContract();
        local expected=_role == "party_A" ? "contract.drive_away_bandits" : "contract.deliver_item";
        if (c == null || c.getType() != expected) return false;
        local state=c.getActiveState() == null ? "-" : c.getActiveState().ID, dest=this.destination(c);
        this.logInfo("COOP_STOCK_BANDIT_QA_RESUMED role="+_role+" state="+state+
            " dest="+(dest == null ? "-" : dest.getTypeID())+" employer="+(c.getEmployer() != null));
        if (_role == "party_A" && (state != "Running" && state != "Return" ||
            (dest != null && dest.isAlive()))) return false;
        if (_role == "party_B" && (state != "Running" || dest == null || !dest.isAlive()))
            return false;
        local town=c.getHome();
        if (town == null || town.isNull()) return false;
        this.m.Role=_role;
        this.m.Contract=c;
        this.m.ID=c.getID();
        this.m.TargetID=dest == null ? 0 : dest.getID();
        this.m.Home=town;
        this.m.DoneCount=manager.getContractsDone();
        this.m.RaidMoney=this.World.Assets.getMoney();
        this.m.OutcomeAt=this.Time.getRealTimeF();
        return true;
    },

    function tickResumedPayout(_world,_root)
    {
        if (this.m.Finished || this.m.Role == null || !_world.isVisible() || _world.isInLoadingScreen()) return;
        local now=this.Time.getRealTimeF();
        if (now-this.m.OutcomeAt > 35.0) throw "STOCK_BANDIT_QA_RESUMED_TURN_IN_TIMEOUT "+this.m.Role;
        if (this.m.Role == "party_A") this.checkHost(_world,_root,now);
        else this.checkGuest(_root,now);
    },

    function tick(_world,_root)
    {
        if (this.m.Finished || this.m.Role == null || !_world.isVisible() || _world.isInLoadingScreen() ||
            !("CoopScopedNative" in _root)) return;
        local now=this.Time.getRealTimeF();
        if (!this.beginOutcome(_root.CoopScopedNative,now)) return;
        if (this.m.OutcomeAt == null) return;
        if (this.m.Role == "party_A" && (!("ReportAt" in this.m) || now >= this.m.ReportAt))
        {
            this.m.ReportAt <- now+3.0;
            local c=this.m.Contract, phase=c.getActiveState(), dest=c.m.Destination, screen=c.m.ActiveScreen;
            this.logInfo("COOP_STOCK_BANDIT_QA_SETTLEMENT phase="+(phase == null ? "-" : phase.ID)+
                " destGone="+(dest == null || dest.isNull())+" pause="+_root.coopNativeWorldPauseState()+
                " localPause="+_world.isPaused()+" menu="+_world.getMenuStack().hasBacksteps()+
                " screen="+(_world.getEventScreen().isVisible() && screen != null ? screen.ID : "-"));
        }
        if (now-this.m.OutcomeAt > 28.0)
        {
            this.m.Finished=true;
            throw "STOCK_BANDIT_QA_TURN_IN_TIMEOUT "+this.m.Role;
        }
        if (this.m.Role == "party_A") this.checkHost(_world,_root,now);
        else this.checkGuest(_root,now);
    }
};
