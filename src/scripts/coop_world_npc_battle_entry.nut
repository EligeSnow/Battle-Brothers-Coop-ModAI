// Host resolves an existing vanilla NPC fight before admitting either player.
// Read-only: never abort a world fight or launch tactics during inspection.
this.coop_world_npc_battle_entry <- {
    function inspect(world,manager,target,role,nearTile,gate,rt)
    {
        if(world==null || manager==null || target==null || nearTile==null || gate==null ||
           rt==null || rt.coopNativeLocalPartyId()!="party_A" || rt.coopNativePeerLink()!="LIVE" ||
           (role!="party_A" && role!="party_B") || !gate.sync(rt) || !target.isInCombat() ||
           !target.isAlive() || target.isAlliedWithPlayer() || !target.isAttackable() ||
           target.isHiddenToPlayer()) return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local view=codec.decode(rt.coopNativeEncounterSnapshot());
        if(view==null || (role=="party_A"?view.A.Id:view.B.Id)!="0") return null;
        local tile=target.getTile(), id=target.getCombatID();
        if(id<=0 || tile==null || nearTile.getDistanceTo(tile)>2 ||
           world.getEntityByID(target.getID())!=target) return null;
        local battle=null;
        foreach(c in manager.m.Combats) if(c.ID==id)
        {
            if(battle!=null || c.IsResolved) return null;
            battle=c;
        }
        if(battle==null) return null;
        local cohort=[], ids={}, found=false;
        foreach(f, side in battle.Factions)
            foreach(ref in side)
            {
                if(ref==null || ("isNull" in ref && ref.isNull())) continue;
                local u=typeof ref=="instance" && "get" in ref ? ref.get():ref;
                if(u==null || !u.isAlive()) continue;
                local n=u.getID();
                if(n<=0 || n in ids || world.getEntityByID(n)!=u || !u.isParty() || u.isLocation() ||
                   u.isPlayerControlled() || u.getCombatID()!=id || u.getFaction()!=f ||
                   gate.blocksId(rt,n) || u.getTroops().len()==0 || cohort.len()>=12) return null;
                ids[n]<-true;
                cohort.push({Id=n,Party=u,Faction=f,Count=u.getTroops().len()});
                if(u==target) found=true;
            }
        if(!found || cohort.len()<2) return null;
        local opponents=false;
        foreach(u in cohort)
            if(u.Party!=target && !target.isAlliedWith(u.Party)) {opponents=true;break;}
        if(!opponents) return null;
        cohort.sort(@(a,b) a.Id<=>b.Id);
        local key=id+"|"+target.getID()+"|"+tile.Coords.X+","+tile.Coords.Y;
        foreach(u in cohort) key+="|"+u.Id+","+u.Faction+","+u.Count;
        return { StockId=id, Target=target, Tile=tile, Role=role, Parties=cohort, Signature=key };
    }
};