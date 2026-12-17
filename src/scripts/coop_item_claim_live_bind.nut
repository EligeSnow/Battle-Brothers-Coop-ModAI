// Native UI Bind callback for the isolated v9 trophy provider. It does not
// call onBattleEnded/gatherLoot/gatherBrothers or edit the campaign Stash.
this.coop_item_claim_live_bind <- {
    m={ C=null, Phase=null, Refusal="not-bound", Production=false },

    function configure(_marker,_cfg)
    {
        return _marker=="BB-COOP-ITEM-CLAIM-LIVE-BIND-QA-1" && this.configureScope(_cfg,false);
    },

    function configureProduction(_cfg)
    {
        return this.configureScope(_cfg,true);
    },

    function configureScope(_cfg,_production)
    {
        if(this.m.C!=null || typeof _cfg!="table") return false;
        foreach(k in ["Role","Seed","Battle","Site","Codec","Commands","Capacity","Stage","OwnedObjects"])
            if(!(k in _cfg)) return false;
        local host=_cfg.Role=="party_A";
        if((!host && _cfg.Role!="party_B") || !_cfg.Commands.key(_cfg.Seed,_cfg.Battle,_cfg.Site) ||
            _cfg.Codec==null || !_cfg.Codec.m.Ready || typeof _cfg.Capacity!="function" ||
            typeof _cfg.Stage!="function" || typeof _cfg.OwnedObjects!="array" ||
            (!host && _cfg.OwnedObjects.len()!=0)) return false;
        this.m.C=_cfg;this.m.Production=_production;
        return true;
    },

    function displays(_rows)
    {
        local c=this.m.C, codec=c.Codec, original={}, seen={}, out=[];
        foreach(item in c.OwnedObjects)
        {
            if(item==null) return null;
            original[""+item.getInstanceID()] <- true;
        }
        foreach(i,row in _rows)
        {
            // Fixed catalogue path, never constructed from raw peer text.
            if(!codec.validRow(row,i+1)) return null;
            local item=codec.m.Factory("scripts/items/"+codec.Paths[row.Type-1]);
            if(item==null) return null;
            local id=""+item.getInstanceID();
            // Check before writing the decorative condition so a mistaken
            // singleton stock factory cannot mutate the actual trophy.
            if(id in original || id in seen) return null;
            local proto=codec.m.Sense(item);
            if(!codec.measured(proto) || !codec.sameType(proto,codec.m.Catalog[row.Type-1]) ||
                !codec.m.Write(item,row.HP,row.Ammo) || !codec.matches(codec.m.Sense(item),row)) return null;
            seen[id] <- true;
            out.push(item);
        }
        return out;
    },

    function bind(_tactical,_state,_doc,_rows,_emit,_publish)
    {
        local c=this.m.C;
        this.m.Refusal="identity";
        if(c==null || this.m.Phase!=null || _tactical==null || _state==null ||
            _state.Role!=c.Role || _state.Encounter!=c.Battle || _state.Opponent!=c.Site ||
            !("LocationResult" in _state) || !("Flow" in _state) || !_state.Flow.m.Closed ||
            typeof _emit!="function" || typeof _publish!="function" ||
            typeof _rows!="array" || _rows.len()<1 || _rows.len()>32 ||
            c.Codec.encode(c.Seed,c.Battle,c.Site,_rows)!=_doc) return null;
        if(c.Role=="party_A")
        {
            this.m.Refusal="original-items";
            local captured=c.Codec.capture(c.OwnedObjects);
            if(captured==null || c.Codec.encode(c.Seed,c.Battle,c.Site,captured.Rows)!=_doc) return null;
        }
        local m=_tactical.m, screen=m.TacticalCombatResultScreen, loot=m.CombatResultLoot;
        this.m.Refusal="screen-handles";
        if(screen==null || loot==null || screen.m.JSHandle==null) return null;
        this.m.Refusal="screen-already-active";
        if(screen.isVisible() || screen.isAnimating()) return null;
        this.m.Refusal="stock-loot-container";
        if(!loot.isResizable() || !loot.isEmpty()) return null;
        this.m.Refusal="screen-routing";
        if(m.MenuStack.hasBacksteps() || _tactical.isInLoadingScreen() ||
            m.TacticalScreen==null || m.StrategicProperties!=null && m.StrategicProperties.IsArenaMode) return null;
        // Exact stock listener, and only its side-effect-free victory branch.
        local victory=_tactical.Const.Tactical.CombatResult, native=_tactical.Tactical.Entities.getCombatResult();
        this.m.Refusal="native-result";
        if(native!=victory.EnemyDestroyed && native!=victory.EnemyRetreated) return null;
        local summary=_tactical.tactical_combat_result_screen_onQueryCombatInformation();
        this.m.Refusal="native-result-summary";
        if(summary==null || summary.result!="win" || !summary.loot || summary.arena) return null;
        local role=c.Role, keys=c.Seed+":"+c.Battle+":"+c.Site, ledger=null, initial=null;
        if(role=="party_A")
        {
            this.m.Refusal="host-ledger";
            if(this.m.Production)
            {
                ledger=this.new("scripts/coop_item_claim_production_ledger");
                if(!ledger.armProduction(c.Codec,c.Seed,c.Battle,c.Site,_doc)) return null;
            }
            else
            {
                ledger=this.new("scripts/coop_item_claim_ledger");
                if(!ledger.arm("BB-COOP-ITEM-CLAIMS-PROTOTYPE-1",c.Codec,c.Seed,c.Battle,c.Site,_doc)) return null;
            }
            initial=ledger.snapshot();
        }
        else
        {
            local slots=[];
            foreach(row in _rows) slots.push({Serial=row.Serial,Status="AVAILABLE",Owner=null});
            initial={Board=keys,Revision=0,Slots=slots};
        }
        this.m.Refusal="display-items";
        local objects=this.displays(_rows);
        if(objects==null) return null;
        local phase=this.new("scripts/coop_item_claim_phase"), ui=this.new("scripts/coop_item_claim_screen");
        this.m.Refusal="screen-adapter";
        local send=phase.pick.bindenv(phase), leave=phase.leave.bindenv(phase);
        local armed=this.m.Production ? ui.armProduction(keys,role,objects,loot,send,leave) :
            ui.arm("BB-COOP-ITEM-CLAIM-SCREEN-QA-1",keys,role,objects,loot,send,leave);
        if(!armed || !ui.showSnapshot(initial)) return null;
        local cfg={Role=role,Seed=c.Seed,Battle=c.Battle,Site=c.Site,Wire=c.Commands,Ui=ui,Ledger=ledger,
            Capacity=c.Capacity,Stage=c.Stage,Emit=_emit,Publish=_publish,
            Refresh=function(view,receipt){return screen.syncSharedTrophies(view,receipt);}};
        this.m.Refusal="phase-or-screen-bind";
        armed=this.m.Production ? phase.armProduction(_state.Flow,cfg) :
            phase.arm("BB-COOP-ITEM-CLAIM-PHASE-QA-1",_state.Flow,cfg);
        if(!armed || !screen.bindSharedTrophies(ui,loot)) return null;
        this.m.Phase=phase;
        this.m.Refusal="native-screen-transition";
        _tactical.setInputLocked(true);
        m.TacticalScreen.hide();
        _tactical.Tooltip.hide();
        _tactical.Cursor.setCursor(_tactical.Const.UI.Cursor.Hand);
        // Uses native JSHandle.asyncCall("show", queryData()). Native stock
        // battle end, its collection, autoloot and native leave are bypassed.
        this.m.Refusal="native-screen-show";
        screen.show();
        this.m.Refusal="none";
        return phase;
    }
};
