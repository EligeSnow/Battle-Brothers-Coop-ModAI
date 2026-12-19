// Candidate builder for an exact already-consented neutral stock patrol.
// Building these tables never changes relations or stock party state.
this.coop_neutral_field_scene_plan <- {
    Allowed={
        Footman="scripts/entity/tactical/humans/noble_footman",
        Mercenary="scripts/entity/tactical/humans/mercenary",
        MercenaryLow="scripts/entity/tactical/humans/mercenary_low",
        MercenaryRanged="scripts/entity/tactical/humans/mercenary_ranged",
        Billman="scripts/entity/tactical/humans/noble_billman",
        Arbalester="scripts/entity/tactical/humans/noble_arbalester",
        Sergeant="scripts/entity/tactical/humans/noble_sergeant",
        Conscript="scripts/entity/tactical/humans/conscript",
        Peasant="scripts/entity/tactical/humans/peasant",
        Greatsword="scripts/entity/tactical/humans/noble_greatsword",
        StandardBearer="scripts/entity/tactical/humans/standard_bearer",
        Militia="scripts/entity/tactical/humans/militia",
        MilitiaRanged="scripts/entity/tactical/humans/militia_ranged",
        MilitiaVeteran="scripts/entity/tactical/humans/militia_veteran",
        MilitiaCaptain="scripts/entity/tactical/humans/militia_captain",
        Gunner="scripts/entity/tactical/humans/gunner"
    },

    function exclusive(world,npc,player)
    {
        local n=0, seenPlayer=false;
        foreach(e in world.getAllEntitiesAtPos(npc.getPos(),this.Const.World.CombatSettings.CombatPlayerDistance))
        {
            if(e==null || !e.isAlive()) continue;
            if(e.isPlayerControlled())
            {
                if(e!=player || seenPlayer) return false;
                seenPlayer=true;
                continue;
            }
            if(!e.isAttackable() || e.getFaction()==0 || e.getVisibilityMult()==0) continue;
            if(e!=npc || e.isLocation() || e.isInCombat()) return false;
            ++n;
        }
        return seenPlayer && n==1;
    },

    function allowedPath(path)
    {
        if(path=="scripts/entity/tactical/wardog") return true;
        foreach(known in this.Allowed) if(known==path) return true;
        return false;
    },

    // Only reviewed local stock paths. Stock dog templates and alternate
    // names can vary, so canonicalize by identical ID, variant, row and
    // path rather than assuming a template key used by the game archive.
    function neutralCatalog(_known)
    {
        if(typeof _known!="table") return null;
        local byToken={},byNative={};
        foreach(name,x in _known)
        {
            if(typeof name!="string" || typeof x!="table" || !("Script" in x)) continue;
            local path=x.Script;
            if(name in this.Allowed && this.Allowed[name]!=path) return null;
            if(!this.allowedPath(path) || name.len()<1 || name.len()>40) continue;
            local clean=true;
            foreach(c in name)
                if(!((c>=48 && c<=57) || (c>=65 && c<=90) || (c>=97 && c<=122))) clean=false;
            if(!clean) continue;
            if(!("ID" in x) || typeof x.ID!="integer" || x.ID<=0 || x.ID>65535 ||
                !("Variant" in x) || typeof x.Variant!="integer" || x.Variant<0 || x.Variant>255 ||
                !("Row" in x) || typeof x.Row!="integer" || x.Row< -128 || x.Row>127) return null;
            local identity=x.ID+","+x.Variant+","+x.Row+"|"+path;
            local token=x.ID+","+x.Variant+","+x.Row+","+name;
            byToken[token]<-{Script=path,Identity=identity,Type=x.ID,Variant=x.Variant,Row=x.Row};
            if(!(identity in byNative)) byNative[identity]<-token;
            else if(token<byNative[identity]) byNative[identity]=token;
        }
        return byNative.len()==0 ? null : {ByToken=byToken,ByNative=byNative};
    },

    function tokens(_known)
    {
        local c=this.neutralCatalog(_known);
        return c==null ? null : c.ByNative;
    },

    function roster(_npc,_known)
    {
        if(_npc==null) return null;
        local map=this.tokens(_known), rows=_npc.getTroops(), ordered=[];
        if(map==null || typeof rows!="array" || rows.len()<1 || rows.len()>24) return null;
        foreach(row in rows)
        {
            if(typeof row!="table" || !("Script" in row) || !("ID" in row) || !("Row" in row) ||
                !("Variant" in row) || ("Callback" in row && row.Callback!=null) ||
                ("Name" in row && row.Name!="")) return null;
            local key=row.ID+","+row.Variant+","+row.Row+"|"+row.Script;
            if(!(key in map)) return null;
            ordered.push(map[key]);
        }
        return this.new("scripts/coop_hostile_troop_manifest").encode(_npc.getID().tostring(),ordered);
    },

    function draft(_world,_player,_npc,_witness,_accepted,_known)
    {
        if(_world==null || _accepted==null || _witness==null || _known==null ||
            _accepted.Kind!="neutral_stock_patrol" || _accepted.Initiator!="party_A" ||
            _accepted.CarryRelation || _accepted.Opponent!=_witness.EnemyId ||
            _npc==null || _npc.isInCombat() || this.exclusive(_world,_npc,_player)==false) return null;
        local ref=this.new("scripts/coop_neutral_world_attack_nomination"),
            current=ref.stockPatrol(_world,_player,_npc);
        if(current==null || current.EnemyId!=_witness.EnemyId || current.X!=_witness.X ||
            current.Y!=_witness.Y || current.Terrain!=_witness.Terrain ||
            current.Track!=_witness.Track || current.Faction!=_witness.Faction ||
            current.Relation!=_witness.Relation || this.roster(_npc,_known)!=_accepted.Roster) return null;
        local id=_npc.getFaction();
        if(typeof id!="integer" || id<=0 || id>=32) return null;
        local map=this.tokens(_known), troops=_npc.getTroops(), entities=[], roster=[];
        if(map==null || troops.len()<1 || troops.len()>24) return null;
        foreach(row in troops)
        {
            if(typeof row!="table" || !("Script" in row) || !("ID" in row) || !("Row" in row) ||
                !("Variant" in row) || ("Callback" in row && row.Callback!=null) ||
                ("Name" in row && row.Name!="")) return null;
            local key=row.ID+","+row.Variant+","+row.Row+"|"+row.Script;
            if(!(key in map)) return null;
            local copy=clone row;
            copy.Faction<-id;
            entities.push(copy);
            roster.push(map[key]);
        }
        local proof=this.new("scripts/coop_hostile_troop_manifest").encode(current.EnemyId,roster);
        if(proof==null || proof!=_accepted.Roster) return null;
        local tile=_npc.getTile(), native=this.Const.Tactical.CombatInfo.getClone();
        native.Tile=tile;
        native.TerrainTemplate=this.Const.World.TerrainTacticalTemplate[tile.TacticalType];
        native.TemporaryEnemies=[id];
        native.Entities=entities;
        native.AllyBanners=[_world.Assets.getBanner()];
        native.EnemyBanners=[_npc.getBanner()];
        native.Parties=[];
        return {Props=native,Enemy=_npc,Player=_player,LocalFaction=current.Faction,
            Relation=current.Relation,Scope=_accepted.Proof,JoinGuest=_accepted.JoinGuest,Roster=proof};
    }
};