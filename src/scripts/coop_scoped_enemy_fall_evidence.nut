// Canonical evidence only. Caller must compare peer evidence before settlement.
this.coop_scoped_enemy_fall_evidence <- {
    function bounded(v, lo, hi)
    {
        return typeof v=="integer" && v>=lo && v<=hi;
    },
    // Bind evidence to the already witnessed actor and roster, not just
    // an untrusted slot number. Never convert a missing actor or empty
    // tile into death; only a native false isAlive qualifies.
    function capture(ctx, entities, constants)
    {
        if(typeof ctx!="table" || !("Before" in ctx) || ctx.Before==null ||
            !("Enemy" in ctx) || ctx.Enemy==null || !("Head" in constants) ||
            !("Body" in constants) || !("EnemyDestroyed" in constants) ||
            !("Enemies" in ctx) || !("Parties" in ctx) || !("Epoch" in ctx) || !("Slot" in ctx) ||
            typeof ctx.Enemies!="array" || typeof ctx.Parties!="array") return null;
        local es=[], ps=[], identified=false;
        try
        {
            foreach(row in ctx.Enemies)
            {
                if(typeof row!="table" || !("Actor" in row) || !("Slot" in row) || row.Actor==null) return null;
                if(row.Slot==ctx.Slot)
                {
                    if(row.Actor!=ctx.Enemy || row.Actor.isAlive()) return null;
                    identified=true;
                }
                local vitals=this.actorVitals(row.Actor,constants);
                if(vitals==null) return null;
                vitals.Slot <- row.Slot;
                es.push(vitals);
            }
            if(!identified) return null;
            foreach(row in ctx.Parties)
            {
                if(typeof row!="table" || !("Actor" in row) || !("Company" in row) || !("Slot" in row) ||
                    (row.Company!="party_A" && row.Company!="party_B") || row.Actor==null) return null;
                local vitals=this.actorVitals(row.Actor,constants);
                if(vitals==null) return null;
                vitals.Slot <- row.Slot;
                vitals.Owner <- row.Company=="party_A" ? "A" : "B";
                ps.push(vitals);
            }
            local finished=entities.isCombatFinished();
            local victory=finished && entities.getCombatResult()==constants.EnemyDestroyed;
            return this.canonical(ctx.Slot,es,ps,finished,victory,ctx.Epoch);
        } catch(e) { return null; }
    },
    function actorVitals(actor, constants)
    {
        if(!actor.isAlive()) return {Fallen=true};
        if(!actor.isPlacedOnMap()) return null;
        local tile=actor.getTile();
        if(tile==null) return null;
        return {Fallen=false,X=tile.SquareCoords.X,Y=tile.SquareCoords.Y,
            HP=actor.getHitpoints().tointeger(), Head=actor.getArmor(constants.Head).tointeger(),
            Body=actor.getArmor(constants.Body).tointeger()};
    },
    function canonical(active, enemies, parties, finished, victory, epoch)
    {
        if(!this.bounded(active,1,64) || !this.bounded(epoch,1,999999) ||
            typeof enemies!="array" || enemies.len()<1 || enemies.len()>64 ||
            typeof parties!="array" || parties.len()<1 || parties.len()>64 ||
            typeof finished!="bool" || typeof victory!="bool") return null;
        local e=clone enemies, p=clone parties, activeFell=false, living=0, aliases={}, tags="";
        foreach(row in e)
        {
            if(typeof row!="table" || !("Slot" in row) || !this.bounded(row.Slot,1,64) ||
                row.Slot in aliases || !("Fallen" in row) || typeof row.Fallen!="bool") return null;
            aliases[row.Slot] <- true;
            if(row.Slot==active) activeFell=row.Fallen;
            if(!row.Fallen) ++living;
        }
        // A live actor, an incomplete result, or a terminal engine state
        // while enemies still live is not evidence of this outcome.
        if(!activeFell || (living==0 ? (!finished || !victory) : (finished || victory))) return null;
        e.sort(@(a,b) a.Slot<=>b.Slot);
        foreach(row in e)
        {
            if(row.Fallen) tags+=";e"+row.Slot+",fallen";
            else
            {
                foreach(field in ["X","Y","HP","Head","Body"])
                    if(!(field in row)) return null;
                if(!this.bounded(row.X,0,255) || !this.bounded(row.Y,0,255) ||
                    !this.bounded(row.HP,1,10000) || !this.bounded(row.Head,0,10000) ||
                    !this.bounded(row.Body,0,10000)) return null;
                tags+=";e"+row.Slot+","+row.X+","+row.Y+","+row.HP+","+row.Head+","+row.Body;
            }
        }
        aliases={};
        foreach(row in p)
        {
            if(typeof row!="table" || !("Owner" in row) || (row.Owner!="A" && row.Owner!="B") ||
                !("Slot" in row) || !this.bounded(row.Slot,1,64) ||
                !("Fallen" in row) || typeof row.Fallen!="bool") return null;
            local key=row.Owner+":"+row.Slot;
            if(key in aliases) return null;
            aliases[key] <- true;
        }
        p.sort(function(a,b){return a.Owner==b.Owner ? a.Slot<=>b.Slot : a.Owner<=>b.Owner;});
        foreach(row in p)
        {
            local key=";p"+row.Owner+":"+row.Slot;
            if(row.Fallen) tags+=key+",fallen";
            else
            {
                foreach(field in ["X","Y","HP","Head","Body"])
                    if(!(field in row)) return null;
                if(!this.bounded(row.X,0,255) || !this.bounded(row.Y,0,255) ||
                    !this.bounded(row.HP,1,10000) || !this.bounded(row.Head,0,10000) ||
                    !this.bounded(row.Body,0,10000)) return null;
                tags+=key+","+row.X+","+row.Y+","+row.HP+","+row.Head+","+row.Body;
            }
        }
        if(tags.len()>1400) return null;
        return {Kind=living==0?"victory":"continue", Epoch=epoch, Body="fallen="+active+tags};
    }
};
