// QA-only, read-only witness around the actual WorldState Assets.update.
// Never advances time, writes stash/roster/money, or calls Assets.update itself.
this.coop_world_resource_observation_qa <- {
    m={NextBeat=0.0,OwnBefore=null,LastGate=null},

    function scope(_ws,_rt)
    {
        if (_ws==null || _rt==null || !("coopNativeWorldPhase" in _rt) ||
            !("coopNativeWorldPauseState" in _rt) || !("coopNativePeerLink" in _rt) ||
            _rt.coopNativeWorldPhase()!="WORLD" || _rt.coopNativePeerLink()!="LIVE") return false;
        local role=_rt.coopNativeLocalPartyId();
        return role=="party_A" || role=="party_B";
    },

    function rawFood(_assets)
    {
        local food=0.0;
        foreach(item in _assets.getStash().getItems())
            if (item!=null && item.isItemType(this.Const.Items.ItemType.Food))
                food+=item.getAmount();
        return food;
    },

    function snapshot(_ws,_rt)
    {
        local a=_ws.m.Assets, w=_ws.World, clock=w.getTime();
        if (a==null || a!=w.Assets) return null;
        local roster=w.getPlayerRoster().getAll(), wages=0;
        foreach(bro in roster) wages+=bro.getDailyCost();
        return {Role=_rt.coopNativeLocalPartyId(),Assets=a,Day=clock.Days,Hour=clock.Hours,
            Paid=a.m.LastDayPaid,TickHour=a.m.LastHourUpdated,FoodClock=a.m.LastFoodConsumed,
            Virtual=_ws.Time.getVirtualTimeF(),Money=a.getMoney(),Food=this.rawFood(a),
            Wages=wages,Meal=a.getDailyFoodCost(),Roster=roster.len(),Consuming=a.isConsumingAssets(),
            Provisions=a.isUsingProvisions(),Paused=_ws.isPaused(),AutoPaused=_ws.m.IsGameAutoPaused,
            Cold=("CoopQAColdRestart" in _rt && _rt.CoopQAColdRestart),
            Shared=_rt.coopNativeWorldPauseState(),Speed=w.getSpeedMult(),
            Goose=w.Flags.get("IsGoldenGoose")==true};
    },

    function line(_s)
    {
        return "role="+_s.Role+" day="+_s.Day+" hour="+_s.Hour+" paid="+_s.Paid+
            " tickHour="+_s.TickHour+" foodClock="+_s.FoodClock+" virtual="+_s.Virtual+
            " money="+_s.Money+" foodRaw="+_s.Food+" wage="+_s.Wages+" meal="+_s.Meal+
            " roster="+_s.Roster+" consume="+_s.Consuming+" provisions="+_s.Provisions+
            " paused="+_s.Paused+" autoPaused="+_s.AutoPaused+" cold="+_s.Cold+
            " shared="+_s.Shared+" speed="+_s.Speed+" goose="+_s.Goose;
    },

    function frame(_ws,_rt)
    {
        if (!this.scope(_ws,_rt)) return;
        local now=_ws.Time.getRealTimeF(), a=_ws.m.Assets;
        if(a==null || a!=_ws.World.Assets) return;
        local gate=_rt.coopNativeWorldPauseState()+"/"+_ws.isPaused()+"/"+_ws.m.IsGameAutoPaused+
            "/"+("CoopQAColdRestart" in _rt && _rt.CoopQAColdRestart)+"/"+_ws.World.getSpeedMult()+
            "/"+a.isConsumingAssets()+"/"+a.isUsingProvisions();
        if (now<this.m.NextBeat && gate==this.m.LastGate) return;
        this.m.NextBeat=now+5.0;
        this.m.LastGate=gate;
        local s=this.snapshot(_ws,_rt);
        if(s!=null) this.logInfo("COOP_RESOURCE_QA_FRAME "+this.line(s));
    },

    function before(_ws,_rt)
    {
        this.m.OwnBefore=null;
        if (!this.scope(_ws,_rt)) return;
        local a=_ws.m.Assets, day=_ws.World.getTime();
        if (a==null || (a.m.LastHourUpdated==day.Hours && !(day.Days>a.m.LastDayPaid && day.Hours>8))) return;
        this.m.OwnBefore=this.snapshot(_ws,_rt);
    },

    function transition(_a,_b)
    {
        if (_a==null || _b==null || _a.Assets!=_b.Assets || _a.Role!=_b.Role ||
            _a.Paused || !_a.Consuming) return null;
        local expectedHour=_a.Hour!=_a.TickHour;
        local expectedWages=_a.Day>_a.Paid && _a.Hour>8;
        if (!expectedHour && !expectedWages) return null;
        local debit=_b.Money-_a.Money, consumed=_a.Food-_b.Food;
        return {Hour=expectedHour,HourlyTick=_b.TickHour==_a.Hour,
            FoodClockOn=_b.FoodClock>=_a.FoodClock,FoodClockDelta=_b.FoodClock-_a.FoodClock,FoodRawDelta=consumed,
            Wage=expectedWages,DailyTick=_b.Paid==_a.Day,MoneyDelta=debit,
            ExpectedMoneyDelta=expectedWages?((_a.Goose?15:0)-_a.Wages):0};
    },

    function after(_ws,_rt)
    {
        local a=this.m.OwnBefore;
        this.m.OwnBefore=null;
        if (a==null || !this.scope(_ws,_rt)) return;
        local b=this.snapshot(_ws,_rt), event=this.transition(a,b);
        if (event==null)
        {
            this.logInfo("COOP_RESOURCE_QA_UPDATE_GATED "+this.line(a));
            return;
        }
        this.logInfo("COOP_RESOURCE_QA_NATIVE_UPDATE "+this.line(b)+" hourDue="+event.Hour+
            " hourlyTick="+event.HourlyTick+" foodClockMonotonic="+event.FoodClockOn+
            " foodClockDelta="+event.FoodClockDelta+" foodRawConsumed="+event.FoodRawDelta+" wageDue="+event.Wage+" dailyTick="+event.DailyTick+
            " moneyDelta="+event.MoneyDelta+" expectedStockWageDelta="+event.ExpectedMoneyDelta);
    }
};

