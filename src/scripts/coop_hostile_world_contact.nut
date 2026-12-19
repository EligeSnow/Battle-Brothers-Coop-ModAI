// Host defensive encounter candidate from the stock AI contact callback.
// Deliberately separate from guest map observation markers and battle launch.
// Integration must deliver this contact from the authoritative AI only.
this.coop_hostile_world_contact <- {
    m={Ticket=null,Lease=null},

    function inspect(_rt,_world,_npc,_player,_view)
    {
        if (_rt==null || _world==null || _npc==null || _player==null ||
            _rt.coopNativeLocalPartyId()!="party_A" || _rt.coopNativePeerLink()!="LIVE" ||
            _rt.coopNativeWorldPhase()!="WORLD" || _world.State.getPlayer()!=_player ||
            !_player.isAlive() || !_player.isPlayerControlled() ||
            !_npc.isAlive() || !_npc.isParty() || _npc.isLocation() || _npc.isPlayerControlled() ||
            _npc.isAlliedWithPlayer() || !_npc.isAttackable() || !_npc.isDiscovered() ||
            _npc.isHiddenToPlayer() || _npc.getFaction()==this.Const.Faction.None ||
            _npc.getStrength()<=0 ||
            ("OnCombatWithPlayerCallback" in _npc.m && _npc.m.OnCombatWithPlayerCallback!=null))
            return null;
        local id=_npc.getID(), n=_npc.getTile(), p=_player.getTile();
        if (typeof id!="integer" || id<=0 || _world.getEntityByID(id)!=_npc || n==null || p==null ||
            !_world.isValidTile(n.Coords.X,n.Coords.Y) || !_world.isValidTile(p.Coords.X,p.Coords.Y)) return null;
        // The AI actually reached stock CombatDistance; hex proximity alone
        // is not evidence that the unit completed its attack order.
        local distance=_npc.getDistanceTo(_player);
        if (!(distance>=0 && distance<=this.Const.World.CombatSettings.CombatDistance)) return null;
        local gate=this.new("scripts/coop_world_combat_admission");
        local q={Encounters=_view,Role="party_A",AttackerTile=p,Opponent=_npc,
            ExpectedOpponent=id.tostring(),ExpectedX=n.Coords.X,ExpectedY=n.Coords.Y,
            JoinEncounter=null,AlliedConsent=false,EntryAllowed=true,AllyTile=null};
        local checked=gate.check(q);
        if (checked.Why!="initial" || checked.Together) return null;
        return {Id=id.tostring(),NX=n.Coords.X,NY=n.Coords.Y,PX=p.Coords.X,PY=p.Coords.Y,
            Terrain=checked.Terrain};
    },

    function roster(_npc,_catalog)
    {
        local troops=_npc.getTroops();
        if (troops==null) return null;
        foreach (t in troops)
            if (("Callback" in t && t.Callback!=null) || ("Name" in t && t.Name!="")) return null;
        return this.new("scripts/coop_hostile_troop_manifest").capture(_npc,_catalog);
    },

    // Use only where stock ai_world_attack schedules the callback for the
    // actual player target, not on visual proximity and not on remote RPC.
    function fromStockAttack(_rt,_world,_time,_npc,_player,_catalog)
    {
        if (this.m.Ticket!=null || this.m.Lease!=null || _rt==null || _time==null || _catalog==null) return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local scope=codec.decode(_rt.coopNativeEncounterSnapshot());
        local hit=this.inspect(_rt,_world,_npc,_player,scope);
        local seed=_rt.coopNativeSessionSeed();
        if (hit==null || seed=="0" || !codec.boundedDecimal(seed,"18446744073709551615")) return false;
        local roster=this.roster(_npc,_catalog);
        if (roster==null) return false;
        this.m.Ticket={Seed=seed,NPC=_npc,Player=_player,Hit=hit,Roster=roster,
            Opened=_time.getRealTimeF(),Catalog=_catalog};
        return true;
    },

    function check(_rt,_world,_time)
    {
        local t=this.m.Ticket;
        if(t==null) return null;
        local now=_time.getRealTimeF();
        if (_rt.coopNativeSessionSeed()!=t.Seed || now<t.Opened || now-t.Opened>5.0)
        {
            this.m.Ticket=null; return null;
        }
        local codec=this.new("scripts/coop_encounter_snapshot");
        local hit=this.inspect(_rt,_world,t.NPC,t.Player,codec.decode(_rt.coopNativeEncounterSnapshot()));
        if (hit==null || hit.Id!=t.Hit.Id || hit.NX!=t.Hit.NX || hit.NY!=t.Hit.NY ||
            hit.PX!=t.Hit.PX || hit.PY!=t.Hit.PY || hit.Terrain!=t.Hit.Terrain ||
            this.roster(t.NPC,t.Catalog)!=t.Roster)
        {
            this.m.Ticket=null; return null;
        }
        return t;
    },

    // Reserve only after both clients saw the same locally verified roster.
    // The local game adapter must still prepare the scene before claiming.
    function reserve(_rt,_world,_time,_acknowledgedRoster)
    {
        if(this.m.Lease!=null || _rt==null || _time==null ||
            !("coopNativeAdmitVerifiedHostWorldEncounter" in _rt) ||
            !("coopNativeFinalizeHostWorldAdmission" in _rt)) return null;
        local order=this.take(_rt,_world,_time,_acknowledgedRoster);
        if(order==null) return null;
        local admitted=_rt.coopNativeAdmitVerifiedHostWorldEncounter(order.Opponent);
        if(typeof admitted!="string" || admitted.find("ADMITTED:")!=0) return null;
        local id=admitted.slice(9);
        if(id=="0" || !this.new("scripts/coop_encounter_snapshot").boundedDecimal(id,"18446744073709551615"))
            return null;
        this.m.Lease={Id=id,Enemy=order.Opponent,Order=order,Seed=_rt.coopNativeSessionSeed(),
            Until=_time.getRealTimeF()+5.0};
        return {Id=id,Order=clone order};
    },

    function finish(_rt,_time,_id,_opponent,_claim)
    {
        local l=this.m.Lease;
        if(l==null || _rt==null || _time==null || _id!=l.Id || _opponent!=l.Enemy ||
            _rt.coopNativeLocalPartyId()!="party_A" || _rt.coopNativeSessionSeed()!=l.Seed)
            return false;
        if(_claim && (_rt.coopNativePeerLink()!="LIVE" || _time.getRealTimeF()>=l.Until))
            return false;
        local reply=_rt.coopNativeFinalizeHostWorldAdmission((_claim?"claim":"abort")+"|"+l.Id+"|"+l.Enemy);
        if(reply!=(_claim?"CLAIMED":"ABORTED")) return false;
        this.m.Lease=null;
        return true;
    },

    function expire(_rt,_time)
    {
        local l=this.m.Lease;
        return l!=null && (_time.getRealTimeF()>=l.Until || _rt.coopNativePeerLink()!="LIVE") &&
            this.finish(_rt,_time,l.Id,l.Enemy,false);
    },

    // Caller announces the roster and waits for its own scoped ACK. After
    // that, take this one-shot contact immediately before native admission.
    // No calls to onEnteringCombatWithPlayer/showCombatDialog or stock UI.
    function take(_rt,_world,_time,_acknowledgedRoster)
    {
        local t=this.check(_rt,_world,_time);
        if(t==null || _acknowledgedRoster!=t.Roster) return null;
        this.m.Ticket=null;
        return {Opponent=t.Hit.Id,X=t.Hit.NX,Y=t.Hit.NY,Terrain=t.Hit.Terrain,
            TargetRole="party_A",PlayerInitiated=false,Roster=t.Roster};
    }
};

