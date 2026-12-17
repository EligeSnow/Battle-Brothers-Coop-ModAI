// Binds explicit contract actions to the stock event presentation. The
// runtime owns tick() and refresh; this component never opens a town.
this.coop_contract_event_view <- {
    m={Control=null,Root=null,Refresh=null,Labels=null,Bound=null,Next=15000,SeenStage=null},
    function attach(_controller,_root,_refresh,_labels)
    {
        if(this.m.Control!=null || _controller==null || _root==null ||
            typeof _refresh!="function" || typeof _labels!="table") return false;
        foreach(k in ["Invite","Select","Accept"])
            if(!(k in _labels) || typeof _labels[k]!="string" ||
                _labels[k].len()==0 || _labels[k].len()>96) return false;
        this.m.Control=_controller;this.m.Root=_root;this.m.Refresh=_refresh;
        this.m.Labels=clone _labels;
        return true;
    },
    function isContractScreen(_screen)
    {
        if(_screen==null) return false;
        // The adopted stock class exposes m via its delegate; checking
        // raw membership would suppress legitimate native contract screens.
        try { return _screen.m.IsContract==true; }
        catch(_) { return false; }
    },
    function candidate(_screen,_c)
    {
        local c=this.m.Control,r=this.m.Root;
        if(c==null || _c==null || !this.isContractScreen(_screen) ||
            c.m.World.Contracts.m.LastShown!=_c || c.m.World.Contracts.getActiveContract()!=null ||
            _c.m.ActiveScreen==null || _c.m.ActiveScreen.ID!="Overview") return null;
        local role=r.coopNativeLocalPartyId();
        if(role=="party_A" && c.m.Stage=="IDLE" && c.objective(c.policy(),_c)!=null)
            return "Invite";
        if(role=="party_B" && c.m.Stage=="CHOOSE" && c.m.Contract==null &&
            c.m.Policy!=null && c.m.Proposal!=null &&
            c.m.Policy.objectiveKey(c.objective(c.m.Policy,_c))==c.m.Proposal.Key)
            return "Select";
        return null;
    },
    function render(_screen,_data,_event)
    {
        local m=this.m,c=m.Control;
        m.Bound=null;
        if(c==null || typeof _data!="table" || !("buttons" in _data) ||
            typeof _data.buttons!="array" || _event==null) return _data;
        local intent=this.candidate(_screen,_event);
        if(intent==null) return c.render(_screen,_data,_event,m.Labels.Accept);
        if(m.Next>=16000) return _data;
        foreach(b in _data.buttons) if(b.id>=15000) return _data;
        local id=m.Next++;
        local next=clone _data;
        next.buttons=clone _data.buttons;
        next.buttons.push({id=id,text=m.Labels[intent]});
        m.Bound={Screen=_screen,Contract=_event,ID=id,Action=intent};
        return next;
    },
    function press(_screen,_id,_stockScreenInput,_stockManagerInput)
    {
        local m=this.m,c=m.Control;
        if(c==null) return _stockScreenInput.call(_screen,_id);
        if(typeof _id!="integer" || _id<15000 || _id>=16000)
            return c.buttonFromUI(_screen,_id,_stockScreenInput,_stockManagerInput);
        local b=m.Bound;
        if(b==null || b.Screen!=_screen || b.ID!=_id || !_screen.isVisible() ||
            _screen.isAnimating() || this.candidate(_screen,b.Contract)!=b.Action) return null;
        m.Bound=null;
        local ok=b.Action=="Invite" ? c.inviteFromUI(_screen,b.Contract) :
            c.selectGuestOfferFromUI(_screen,b.Contract);
        if(ok && b.Action=="Select") m.Refresh(_screen,b.Contract);
        return ok;
    },
    function hidden(_screen)
    {
        local m=this.m;
        if(m.Bound!=null && m.Bound.Screen==_screen) m.Bound=null;
        if(m.Control!=null) m.Control.screenHidden(_screen);
    },
    function tick(_screen)
    {
        local m=this.m,c=m.Control;
        if(c==null) return null;
        local stage=c.tick();
        if(stage!=m.SeenStage && stage=="CHOOSE" && _screen!=null && _screen.isVisible() &&
            !_screen.isAnimating() && _screen.m.IsContract)
        {
            local current=c.m.World.Contracts.m.LastShown;
            if(current!=null && current.m.ActiveScreen!=null && current.m.ActiveScreen.ID=="Overview")
                m.Refresh(_screen,current);
        }
        m.SeenStage=stage;
        return stage;
    }
};
