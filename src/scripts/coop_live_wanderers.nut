// Latest-only map observations. No AI, attack target, loot or save authority.
this.coop_live_wanderers <- {
    m={Seed=null, Sequence=0, LastBody=null, LastAccepted=null, AcceptedSequence="0", Markers=null},

    function configure( _seed )
    {
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (typeof _seed != "string" || _seed == "0" || !codec.boundedDecimal(_seed,"18446744073709551615"))
            return false;
        if (this.m.Seed != null) return _seed == this.m.Seed;
        this.m.Seed=_seed;
        this.m.Markers={};
        return true;
    },

    function classify( _unit, _world )
    {
        if (_unit == null || !_unit.isAlive() || !_unit.isParty() || _unit.isLocation() ||
            _unit.isPlayerControlled() || _unit.getFaction() == this.Const.Faction.None ||
            _unit.getVisibilityMult() <= 0.0) return 0;
        local faction=_world.FactionManager.getFaction(_unit.getFaction());
        if (faction == null) return 0;
        if (faction.getType() == this.Const.FactionType.Beasts) return 3;
        if (_unit.getFlags().get("IsMercenaries")) return 4;
        local footprints=this.Const.World.FootprintsType, trail=_unit.getFootprintType();
        if (trail==footprints.CityState) return 5;
        if (trail==footprints.Nobles) return 6;
        if (trail==footprints.Militia) return 7;
        return _unit.isAlliedWithPlayer() || !_unit.isAttackable() ? 2 : 1;
    },

    function record( _world,_unit,_rows,_ids )
    {
        local family=this.classify(_unit,_world);
        if (family==0 || !_unit.isDiscovered() || _unit.isHiddenToPlayer()) return;
        local tile=_unit.getTile(), id=_unit.getID();
        if (tile==null || id<1 || id in _ids) return;
        local c=tile.Coords;
        if (c.X < -999999 || c.X > 999999 || c.Y < -999999 || c.Y > 999999 ||
            !_world.isValidTile(c.X,c.Y)) return;
        _ids[id] <- true;
        _rows.push({Id=id,X=c.X,Y=c.Y,Family=family});
    },

    function collect( _world )
    {
        local rows=[], ids={};
        foreach (faction in _world.FactionManager.getFactions())
            if (faction!=null)
                foreach (unit in faction.getUnits()) this.record(_world,unit,rows,ids);
        // Vanilla EntityManager.updateMercenaries creates independent
        // companies directly and owns these weak refs, unlike faction patrols.
        foreach (ref in _world.EntityManager.getMercenaries())
            if (ref!=null && !ref.isNull()) this.record(_world,ref.get(),rows,ids);
        if (rows.len()>32)
        {
            // Reserve room for stock companies that would otherwise be
            // starved by older generic sightings. Cap the reservation so
            // it cannot replace the rest of the map with one category.
            local specific=[], generic=[];
            rows.sort(@(a,b) a.Id<=>b.Id);
            foreach (r in rows) (r.Family>=4?specific:generic).push(r);
            local selected=[], added={}, buckets=[[],[],[],[]];
            foreach(r in specific) buckets[r.Family-4].push(r);
            // Give each represented kind a slot before any kind gets another.
            for(local depth=0;depth<12 && selected.len()<12;++depth)
            {
                foreach(bucket in buckets)
                {
                    if (depth>=bucket.len() || selected.len()>=12) continue;
                    local r=bucket[depth];
                    selected.push(r); added[r.Id] <- true;
                }
            }
            local remaining=32-selected.len();
            local ordinary=generic.len()>remaining?remaining:generic.len();
            selected.extend(generic.slice(0,ordinary));
            foreach(r in specific)
            {
                if(selected.len()>=32) break;
                if(!(r.Id in added)) selected.push(r);
            }
            rows=selected;
        }
        rows.sort(@(a,b) a.Id<=>b.Id);
        return rows;
    },

    function body( _rows )
    {
        local count=_rows.len() > 32 ? 32 : _rows.len(), wire="count="+count;
        for (local i=0;i<count;++i)
        {
            local r=_rows[i];
            wire+=";"+r.Id+","+r.X+","+r.Y+","+r.Family;
        }
        return wire;
    },

    function publish( _root, _world )
    {
        if (this.m.Seed == null || this.m.Sequence >= 2147483647) return false;
        local content=this.body(this.collect(_world));
        if (content == this.m.LastBody) return true;
        local wire="HM1;seq="+(this.m.Sequence+1)+";seed="+this.m.Seed+";"+content;
        if (_root.coopNativePublishHostileMap(wire) != "QUEUED") return false;
        ++this.m.Sequence;
        this.m.LastBody=content;
        return true;
    },

    function decode( _wire, _world )
    {
        if (this.m.Seed == null || typeof _wire != "string" || _wire.len() > 1260) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), coords=this.new("scripts/coop_world_sync");
        local f=c.pieces(_wire,59);
        if (f.len() < 4 || f.len() > 36 || f[0] != "HM1" || f[1].find("seq=") != 0 ||
            f[2] != "seed="+this.m.Seed || f[3] != "count="+(f.len()-4)) return null;
        local seq=f[1].slice(4);
        if (seq == "0" || !c.boundedDecimal(seq,"2147483647")) return null;
        local prev=0, rows=[];
        for (local i=4;i<f.len();++i)
        {
            local r=c.pieces(f[i],44);
            if (r.len() != 4 || !c.boundedDecimal(r[0],"2147483647") ||
                (r[3].len()!=1 || r[3][0]<49 || r[3][0]>55)) return null;
            local id=r[0].tointeger(), x=coords.parseTileCoordinate(r[1]), y=coords.parseTileCoordinate(r[2]);
            if (id <= prev || x == null || y == null || !_world.isValidTile(x,y)) return null;
            local tile=_world.getTile(x,y);
            if (tile == null) return null;
            rows.push({Id=id, Tile=tile, Family=r[3].tointeger()});
            prev=id;
        }
        return {Sequence=seq,Rows=rows};
    },

    function isSeenNative( _world, _row )
    {
        // A still-visible local stock actor at precisely this identity/tile
        // does not need another sprite. Never delete or change it.
        local u=_world.getEntityByID(_row.Id);
        if (this.classify(u,_world) != _row.Family || !u.isDiscovered() || u.isHiddenToPlayer()) return false;
        local tile=u.getTile();
        return tile != null && tile.ID == _row.Tile.ID;
    },

    function draw( _wire, _world )
    {
        local doc=this.decode(_wire,_world);
        if (doc == null) return false;
        local order=this.new("scripts/coop_world_sync").compareDecimal(doc.Sequence,this.m.AcceptedSequence);
        if (order < 0 || (order == 0 && _wire != this.m.LastAccepted)) return false;
        local next={}, made=[];
        foreach (r in doc.Rows)
        {
            // Replication must not uncover local fog of war.
            if (!r.Tile.IsDiscovered || this.isSeenNative(_world,r)) continue;
            local marker=r.Id in this.m.Markers ? this.m.Markers[r.Id] : null;
            if (marker == null || !marker.isAlive() || marker.getObservationFamily() != r.Family)
            {
                marker=_world.spawnEntity("scripts/coop_wanderer_marker",r.Tile.Coords);
                if (marker != null) made.push(marker);
                if (marker == null || !marker.bindObservation(r.Id,r.Family))
                {
                    foreach (m in made) if (m.isAlive()) m.die();
                    return false;
                }
            }
            next[r.Id] <- marker;
        }
        foreach (r in doc.Rows)
        {
            if (!(r.Id in next)) continue;
            local marker=next[r.Id], tile=marker.getTile();
            if (tile == null || tile.ID != r.Tile.ID)
                marker.setPos(this.createVec(r.Tile.Pos.X,r.Tile.Pos.Y));
        }
        foreach (id,old in this.m.Markers)
            if ((!(id in next) || next[id] != old) && old.isAlive()) old.die();
        this.m.Markers=next;
        this.m.AcceptedSequence=doc.Sequence;
        this.m.LastAccepted=_wire;
        return true;
    },

    function detachBeforeSave()
    {
        if (this.m.Markers == null) return false;
        foreach (id, marker in this.m.Markers)
        {
            if (marker.isAlive()) marker.die();
            if (marker.isAlive()) return false;
        }
        this.m.Markers={};
        return true;
    }
};

