// Host-side eligibility for offering the REMOTE company to the stock world
// attack scorer. A map marker remains inert for every other AI behavior.
// This module neither picks a target nor opens/reserves any encounter.
this.coop_guest_defense_target <- {
    // Inputs: the accepted host world-sync state and the guest's own
    // validated roster report and stock scale settings for this session.
    // Verifies topic/identity bindings, then mirrors player_party.updateStrength.
    function fromWorldSync(rt,sync,guest,minScale,maxScale,paused)
    {
        if(rt==null || sync==null || typeof guest!="table" || !("id" in guest) || !("seed" in guest) ||
            !("brothers" in guest) || typeof guest.brothers!="array" ||
            guest.brothers.len()==0 || guest.brothers.len()>64 ||
            !("m" in sync) || sync.m.LocalId!="party_A" || sync.m.RemoteId!="party_B" ||
            sync.m.RemoteEntity==null || rt.coopNativeLocalPartyId()!="party_A" || rt.coopNativePeerLink()!="LIVE" ||
            sync.m.ExpectedSeed!=rt.coopNativeSessionSeed() || guest.id!="party_B" ||
            guest.seed!=sync.m.ExpectedSeed || typeof sync.m.LastSnapshotText!="string" ||
            typeof minScale!="integer" || typeof maxScale!="integer" ||
            minScale<0 || maxScale<1 || minScale>maxScale || maxScale>64 || typeof paused!="bool") return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local f=codec.pieces(sync.m.LastSnapshotText,59);
        if(f.len()!=6 || f[0]!="W1" || f[1]!="seq="+sync.m.LastSequence ||
            f[2]!="seed="+guest.seed || f[4].slice(0,2)!="B=") return null;
        local tile=sync.parsePair(f[4].slice(2));
        if(tile==null) return null;
        local levels=[];
        foreach(b in guest.brothers)
        {
            if(typeof b!="table" || !("level" in b) || typeof b.level!="integer" ||
                b.level<1 || b.level>100) return null;
            levels.push(b.level);
        }
        if(levels.len()>maxScale) levels.sort(function(a,b){return b-a;});
        local strength=levels.len()<minScale?10*(minScale-levels.len()):0;
        foreach(i,level in levels)
        {
            if(i>=maxScale) break;
            strength+=10+(level-1)*2;
        }
        return {Role="party_B",Marker=sync.m.RemoteEntity,Seed=guest.seed,Seq=sync.m.LastSequence,
            X=tile.X,Y=tile.Y,Strength=strength,Paused=paused};
    },

    function inspect(rt,world,attacker,marker,projection)
    {
        if(rt==null || world==null || attacker==null || marker==null || typeof projection!="table" ||
            rt.coopNativeLocalPartyId()!="party_A" || rt.coopNativePeerLink()!="LIVE" ||
            rt.coopNativeWorldPhase()!="WORLD") return null;
        foreach(key in ["Role","Marker","Seed","Seq","Strength","Paused","X","Y"])
            if(!(key in projection)) return null;
        if(typeof projection.Seed!="string" || typeof projection.Seq!="string" || typeof projection.Paused!="bool" ||
            typeof projection.X!="integer" || typeof projection.Y!="integer") return null;
        local codec=this.new("scripts/coop_encounter_snapshot");
        local view=codec.decode(rt.coopNativeEncounterSnapshot());
        // Initially scope this to two idle companies; no change to independent
        // fights or reinforcement. Never turn a display marker into a player.
        if(view==null || view.A.Id!="0" || view.B.Id!="0" ||
            projection.Role!="party_B" || projection.Marker!=marker || projection.Seed=="0" ||
            projection.Seed!=rt.coopNativeSessionSeed() ||
            !codec.boundedDecimal(projection.Seed,"18446744073709551615") ||
            !codec.boundedDecimal(projection.Seq,"18446744073709551615") || projection.Seq=="0" ||
            typeof projection.Strength!="integer" || projection.Strength<=0 ||
            projection.Strength>100000 || projection.Paused) return null;
        if(!attacker.isAlive() || !attacker.isParty() || attacker.isLocation() || attacker.isInCombat() ||
            attacker.isPlayerControlled() || attacker.isAlliedWithPlayer() ||
            attacker.getFaction()==this.Const.Faction.None || !attacker.isAttackable() ||
            attacker.getVisibilityMult()<=0 || attacker.getStrength()<=0 ||
            ("OnCombatWithPlayerCallback" in attacker.m && attacker.m.OnCombatWithPlayerCallback!=null)) return null;
        if(!marker.isAlive() || !marker.isParty() || marker.isLocation() || marker.isPlayerControlled() ||
            marker.isAttackable() || marker.isAttackableByAI() || marker.getVisibilityMult()<=0 ||
            !("CoopCompanyId" in marker.m) || marker.m.CoopCompanyId!="party_B" ||
            !("LastRemoteSequence" in marker.m) || marker.m.LastRemoteSequence!=projection.Seq) return null;
        local ai=attacker.getID(), mi=marker.getID(), a=attacker.getTile(), g=marker.getTile();
        if(ai<=0 || mi<=0 || ai==mi || world.getEntityByID(ai)!=attacker || world.getEntityByID(mi)!=marker ||
            a==null || g==null || world.State.getPlayer()==marker ||
            !world.isValidTile(a.Coords.X,a.Coords.Y) || !world.isValidTile(g.Coords.X,g.Coords.Y) ||
            g.Coords.X!=projection.X || g.Coords.Y!=projection.Y) return null;
        return {Enemy=attacker, EnemyId=ai.tostring(), Marker=marker, Role="party_B", Seed=projection.Seed,
            Seq=projection.Seq, GuestX=projection.X, GuestY=projection.Y, Strength=projection.Strength};
    },

    // Caller must invoke only from execution of the stock behavior's actual
    // selected target (not from a proximity tick or a client attack request).
    function onSelectedContact(rt,world,attacker,selected,projection)
    {
        local p=this.inspect(rt,world,attacker,selected,projection);
        if(p==null) return null;
        local d=attacker.getDistanceTo(selected);
        if(!(d>=0 && d<=this.Const.World.CombatSettings.CombatDistance)) return null;
        return p;
    }
};
