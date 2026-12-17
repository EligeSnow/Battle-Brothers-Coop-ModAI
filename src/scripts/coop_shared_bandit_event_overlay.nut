// Detached opt-in event-screen adapter, not an installed overlay.
// Use decorate after the original convertEventToUIData, dispatch instead of
// the original onButtonPressed only for its reserved IDs. No network IO.
this.coop_shared_bandit_event_overlay <- {
    m={NextId=16384, Binding=null},

    function decorate(_screen,_data,_event,_offer,_label)
    {
        this.m.Binding=null;
        if (_screen == null || !_screen.m.IsContract || _offer == null ||
            typeof _data != "table" || !("buttons" in _data) ||
            typeof _data.buttons != "array" || typeof _label != "string" ||
            _label.len() == 0 || _event == null || _offer.Contract != _event ||
            _event.m.ActiveScreen == null || _event.m.ActiveScreen.ID != "Overview" ||
            !_offer.Frontier() || !_offer.Policy.matchesSession(_offer.Runtime) ||
            _offer.Policy.m.Declined || _offer.Policy.m.LocalAccepted ||
            _offer.Adapter.m.Policy != null || _offer.World.Contracts.m.LastShown != _event ||
            _offer.World.Contracts.getActiveContract() != null ||
            this.m.NextId >= 32767) return _data;
        local stockZero=false;
        foreach (button in _data.buttons)
        {
            if (button.id == 0) stockZero=true;
            if (button.id >= 16384 && button.id < 32767) return _data;
        }
        if (!stockZero) return _data;
        local scout=this.new("scripts/coop_shared_bandit_acceptance");
        scout.m=clone scout.m;
        scout.m.Policy=_offer.Policy;
        if (scout.preview(_event) == null) return _data;
        local id=this.m.NextId++;
        this.m.Binding={Screen=_screen, Id=id, Offer=_offer};
        local data=clone _data;
        data.buttons=clone _data.buttons;
        data.buttons.push({id=id,text=_label});
        return data;
    },

    // In production call only from the event-screen UI callback. The ID
    // distinguishes it from stock event/world hotkeys (which use only 0..3).
    function dispatch(_screen,_button,_stockScreenInput,_stockManagerInput)
    {
        if (typeof _button != "integer" || _button < 16384 || _button >= 32767)
        {
            if (_button == 0 && this.m.Binding != null && this.m.Binding.Screen == _screen)
                this.m.Binding=null; // normal accept never becomes shared
            return _stockScreenInput.call(_screen,_button);
        }
        local b=this.m.Binding;
        if (b == null || b.Id != _button || b.Screen != _screen ||
            !_screen.m.IsContract || !_screen.isVisible() || _screen.isAnimating())
            return null;
        this.m.Binding=null;
        local o=b.Offer, manager=o.World.Contracts;
        if (manager.m.LastShown != o.Contract || manager.m.IsEventVisible != true ||
            o.Contract.m.ActiveScreen == null || o.Contract.m.ActiveScreen.ID != "Overview" ||
            !o.Adapter.armLocal(o.Runtime,o.World,o.Policy,o.Contract,o.Frontier,true)) return null;
        return o.Adapter.dispatch(manager,0,true,_stockManagerInput);
    },

    function invalidate(_screen)
    {
        if (this.m.Binding != null && this.m.Binding.Screen == _screen) this.m.Binding=null;
    }
};
