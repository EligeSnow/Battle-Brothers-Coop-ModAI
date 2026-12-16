// Host-visible hostile markers are disposable rendering objects on the guest.
// A marker's disappearance is not a world defeat or a payout condition.
this.coop_hostile_world_markers <- {
    m={Seed=null, Seq="0", Previous=null, Markers=null, Detached=false},

    function configure( _seed )
    {
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (typeof _seed != "string" || !codec.boundedDecimal(_seed,"18446744073709551615")) return false;
        if (this.m.Seed != null) return this.m.Seed == _seed;
        this.m.Seed=_seed;
        this.m.Markers={};
        return true;
    },

    function get( _id )
    {
        if (this.m.Markers == null || !(_id in this.m.Markers)) return null;
        local marker=this.m.Markers[_id];
        return marker.isAlive() ? marker : null;
    },

    function capture( _seq, _units )
    {
        local codec=this.new("scripts/coop_encounter_snapshot");
        if (this.m.Seed == null || typeof _seq != "string" ||
            !codec.boundedDecimal(_seq,"18446744073709551615") || _seq == "0" || _units == null)
            return null;
        local rows=[], seen={};
        foreach (unit in _units)
        {
            if (unit == null || !unit.isAlive() || !unit.isParty() || unit.isLocation() ||
                !unit.isDiscovered() || unit.isHiddenToPlayer() || unit.isAlliedWithPlayer() || !unit.isAttackable())
                continue;
            local tile=unit.getTile(), id=unit.getID();
            if (tile == null || id <= 0 || id in seen) return null;
            local xy=tile.Coords;
            if (xy.X < -999999 || xy.X > 999999 || xy.Y < -999999 || xy.Y > 999999) return null;
            seen[id] <- true;
            rows.push({ Id=id, X=xy.X, Y=xy.Y });
        }
        rows.sort(function(a,b){return a.Id < b.Id ? -1 : a.Id > b.Id ? 1 : 0;});
        local count=this.Math.min(rows.len(),32);
        local wire="HM1;seq="+_seq+";seed="+this.m.Seed+";count="+count;
        for (local i=0;i<count;++i)
        {
            local r=rows[i];
            // Display family 1 uses a generic hostile-company sprite.
            wire+=";"+r.Id+","+r.X+","+r.Y+",1";
        }
        return wire;
    },

    function decode( _wire, _world )
    {
        if (this.m.Seed == null || typeof _wire != "string" || _wire.len() > 1260) return null;
        local codec=this.new("scripts/coop_encounter_snapshot"), number=this.new("scripts/coop_world_sync");
        local f=codec.pieces(_wire,59);
        if (f.len() < 4 || f.len() > 36 || f[0] != "HM1" || f[1].find("seq=") != 0 ||
            f[2] != "seed="+this.m.Seed || f[3] != "count="+(f.len()-4)) return null;
        local seq=f[1].slice(4);
        if (!codec.boundedDecimal(seq,"18446744073709551615") || seq == "0") return null;
        local rows=[], prev=0;
        for (local i=4;i<f.len();++i)
        {
            local r=codec.pieces(f[i],44);
            if (r.len() != 4 || !codec.boundedDecimal(r[0],"2147483647") ||
                r[0].tointeger() <= prev || r[3] != "1") return null;
            local x=number.parseTileCoordinate(r[1]), y=number.parseTileCoordinate(r[2]);
            if (x == null || y == null || !_world.isValidTile(x,y)) return null;
            local tile=_world.getTile(x,y);
            if (tile == null) return null;
            prev=r[0].tointeger();
            rows.push({ Id=r[0], X=x, Y=y, Tile=tile });
        }
        return { Seq=seq, Rows=rows };
    },

    function apply( _wire, _world )
    {
        local doc=this.decode(_wire,_world);
        if (doc == null) return false;
        local cmp=this.new("scripts/coop_world_sync").compareDecimal(doc.Seq,this.m.Seq);
        if (cmp < 0 || (cmp == 0 && _wire != this.m.Previous)) return false;
        if (cmp == 0 && !this.m.Detached) return true;

        local next={}, made=[];
        foreach (r in doc.Rows)
        {
            local entity=this.get(r.Id);
            if (entity == null)
            {
                entity=_world.spawnEntity("scripts/coop_remote_hostile_marker",r.Tile.Coords);
                if (entity != null) made.push(entity);
                if (entity == null || !entity.bindHostile(r.Id))
                {
                    foreach (forgotten in made) if (forgotten.isAlive()) forgotten.die();
                    return false;
                }
            }
            next[r.Id] <- entity;
        }
        foreach (r in doc.Rows)
            next[r.Id].setPos(this.createVec(r.Tile.Pos.X,r.Tile.Pos.Y));
        foreach (id, old in this.m.Markers)
            if (!(id in next) && old.isAlive()) old.die();
        this.m.Markers=next;
        this.m.Seq=doc.Seq;
        this.m.Previous=_wire;
        this.m.Detached=false;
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
        this.m.Detached=true;
        return true;
    }
};
