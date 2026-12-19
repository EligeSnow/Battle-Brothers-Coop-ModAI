// Opt-in nomination only for Ctrl-click on a nearby, neutral stock patrol.
// No onEnteringCombatWithPlayer, reputation, movement, assignment, transport
// or tactical effects. Never use a remote-company marker as an NPC or PvP team.
this.coop_neutral_world_attack_nomination <- {
    m={Ticket=null},

    function scope(_rt,_ws,_world)
    {
        if (_rt==null || _ws==null || _rt.coopNativeLocalPartyId()!="party_A" ||
            _rt.coopNativePeerLink()!="LIVE" || _rt.coopNativeWorldPhase()!="WORLD" ||
            _ws.isInLoadingScreen() || _ws.m.MenuStack.hasBacksteps() ||
            _world.Assets.isCamping() || _world.Contracts.getActiveContract()!=null ||
            (_ws.m.EscortedEntity!=null && !_ws.m.EscortedEntity.isNull())) return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local view=codec.decode(_rt.coopNativeEncounterSnapshot());
        return view!=null && view.A.Id=="0" && view.B.Id=="0";
    },

    function stockPatrol(_world,_player,_npc)
    {
        if (_npc==null || _player==null || _npc==_player || !_player.isAlive() ||
            !_player.isPlayerControlled() || !_npc.isAlive() || !_npc.isParty() ||
            _npc.isLocation() || _npc.isPlayerControlled() || !_npc.isAttackable() ||
            !(_npc.getVisibilityMult()>0) || _npc.isHiddenToPlayer() || !_npc.isDiscovered() ||
            !_npc.isAlliedWith(_player) || !_npc.isAlliedWithPlayer() ||
            _npc.getFaction()==this.Const.Faction.None ||
            ("OnCombatWithPlayerCallback" in _npc.m && _npc.m.OnCombatWithPlayerCallback!=null))
            return null;
        local id=_npc.getID(), flags=_npc.getFlags(), tile=_npc.getTile(), own=_player.getTile();
        if (typeof id!="integer" || id<=0 || _world.getEntityByID(id)!=_npc ||
            tile==null || own==null || !_world.isValidTile(tile.Coords.X,tile.Coords.Y) ||
            !_world.isValidTile(own.Coords.X,own.Coords.Y) || flags.get("IsCaravan") ||
            flags.get("IsMercenaries") || !flags.get("IsRandomlySpawned")) return null;
        local d=_player.getDistanceTo(_npc);
        if (!(d>=0 && d<=this.Const.World.CombatSettings.CombatPlayerDistance)) return null;

        local f=_world.FactionManager.getFaction(_npc.getFaction());
        if (f==null) return null;
        local ftypes=this.Const.FactionType, tracks=this.Const.World.FootprintsType;
        local ft=f.getType(), track=_npc.getFootprintType();
        if (!((ft==ftypes.NobleHouse && track==tracks.Nobles) ||
              (ft==ftypes.OrientalCityState && track==tracks.CityState) ||
              (ft==ftypes.Settlement && track==tracks.Militia))) return null;
        local troops=_npc.getTroops();
        if (troops==null || troops.len()<1 || troops.len()>24) return null;
        foreach(t in troops)
            if (("Callback" in t && t.Callback!=null) || ("Name" in t && t.Name!="")) return null;
        return {EnemyId=id.tostring(),X=tile.Coords.X,Y=tile.Coords.Y,PX=own.Coords.X,PY=own.Coords.Y,
            Terrain=tile.TacticalType,Track=track,Faction=f,Relation=f.getPlayerRelation()};
    },

    // Call only inside stock WorldState.onMouseInput's actual hit-test loop
    // at the allied-party Force Attack branch, before any stock penalties.
    // Nearby only: do not schedule delayed vanilla AutoAttack as a shortcut.
    function nominate(_rt,_ws,_world,_time,_mouse,_hit)
    {
        if (this.m.Ticket!=null || _mouse==null || _mouse.getState()!=1 ||
            !this.scope(_rt,_ws,_world) || !_ws.m.IsForcingAttack ||
            _ws.isInCameraMovementMode() || _ws.m.WasInCameraMovementMode) return false;
        local player=_ws.getPlayer(), p=this.stockPatrol(_world,player,_hit);
        local seed=_rt.coopNativeSessionSeed();
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (p==null || typeof seed!="string" || seed=="0" ||
            !codec.boundedDecimal(seed,"18446744073709551615")) return false;
        this.m.Ticket={Seed=seed,NPC=_hit,Player=player,P=p,At=_time.getRealTimeF()};
        return true;
    },

    function cancel(){this.m.Ticket=null;},

    function take(_rt,_ws,_world,_time)
    {
        local t=this.m.Ticket;
        this.cancel();
        if (t==null || !this.scope(_rt,_ws,_world) || _rt.coopNativeSessionSeed()!=t.Seed ||
            _ws.getPlayer()!=t.Player) return null;
        local now=_time.getRealTimeF();
        if (!(now>=t.At && now-t.At<=4.0)) return null;
        local p=this.stockPatrol(_world,t.Player,t.NPC), was=t.P;
        if (p==null || p.EnemyId!=was.EnemyId || p.X!=was.X || p.Y!=was.Y ||
            p.PX!=was.PX || p.PY!=was.PY || p.Terrain!=was.Terrain || p.Track!=was.Track ||
            p.Faction!=was.Faction || p.Relation!=was.Relation) return null;
        return {Kind="neutral_stock_patrol",Role="party_A",Seed=t.Seed,HostOpponent=p.EnemyId,
            X=p.X,Y=p.Y,Terrain=p.Terrain,Track=p.Track};
    }
};
