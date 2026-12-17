// Stock location loot is a stash, not the roaming-party numeric bag.
// Generate the normal drops once, only on the host after a native victory.
this.coop_location_loot <- {
    m={ Captured=null, Ack=null, Accepted=null, ItemsWritten=false, Started=null },

    function stock(_site)
    {
        if (_site == null || !_site.isAlive() || !_site.isLocation()) return null;
        local pool=[];
        _site.onDropLootForPlayer(pool);
        local types={"supplies.money":0,"supplies.ammo":1,"supplies.armor_parts":2,"supplies.medicine":3};
        local rows=[0,0,0,0], items=[], seen={};
        foreach(item in pool)
        {
            if (item == null) continue;
            local id=item.getID();
            if (id in types)
            {
                local n=item.getAmount();
                if (typeof n != "integer" && typeof n != "float") return null;
                if (n < 0 || n > 500 || n != n.tointeger()) return null;
                rows[types[id]]+=n.tointeger();
                continue;
            }
            local key=""+item.getInstanceID();
            if (key in seen || items.len() >= 48) return null;
            seen[key] <- true;
            items.push(item);
        }
        local payout=this.new("scripts/coop_campaign_loot_qa");
        return payout.valid(rows) ? {Supplies=rows,Items=items} : null;
    },

    function wire(_seed,_state,_loot)
    {
        local p=this.new("scripts/coop_campaign_loot_qa"), key=p.key(_loot);
        return key == null ? null : "NPSB1;rev=0;LOCATION_LOOT1;seed="+_seed+
            ";battle="+_state.Encounter+";opponent="+_state.Opponent+";supplies="+key;
    },

    function read(_seed,_state,_doc)
    {
        if (typeof _doc != "string" || _doc.len() > 200) return null;
        local c=this.new("scripts/coop_encounter_snapshot"), f=c.pieces(_doc,59);
        if (f.len() != 7 || f[0] != "NPSB1" || f[1] != "rev=0" || f[2] != "LOCATION_LOOT1" ||
            f[3] != "seed="+_seed || f[4] != "battle="+_state.Encounter ||
            f[5] != "opponent="+_state.Opponent || f[6].find("supplies=") != 0) return null;
        local q=c.pieces(f[6].slice(9),44), rows=[];
        if (q.len() != 4) return null;
        foreach(i,n in q)
        {
            if (!c.boundedDecimal(n,i == 0 ? "500" : "50")) return null;
            rows.push(n.tointeger());
        }
        return this.wire(_seed,_state,rows) == _doc ? rows : null;
    },

    function tick(_root,_state,_stash)
    {
        if (this.m.Accepted != null) return true;
        if (this.m.Started == null) this.m.Started=this.Time.getRealTimeF();
        if (this.Time.getRealTimeF()-this.m.Started > 20.0 || _root.coopNativePeerLink() != "LIVE")
            throw "LOCATION_PILOT_NATIVE_LOOT_TIMEOUT";
        local seed=_root.coopNativeSessionSeed();
        if (_state.Role == "party_A")
        {
            if (this.m.Captured == null)
            {
                local t=_state.LocationResult.m.Ticket;
                local site=_state.LocationResult.checkSite(t.Plan,"party_A");
                this.m.Captured=this.stock(site);
                if (this.m.Captured == null || !this.canStash(_stash))
                    throw "LOCATION_PILOT_NATIVE_LOOT_UNSUPPORTED";
            }
            if (this.m.Ack == null)
            {
                local sent=_root.coopNativePublishNpcEntityStream(this.wire(seed,_state,this.m.Captured.Supplies));
                if (sent.find("QUEUED:") == 0) this.m.Ack=sent.slice(7);
                return false;
            }
            if (_root.coopNativeNpcEntityStreamAckedRevision() != this.m.Ack) return false;
            this.m.Accepted=this.m.Captured.Supplies;
        }
        else
        {
            local doc=_root.coopNativeNextNpcEntityStream();
            if (doc == "UNAVAILABLE") return false;
            this.m.Accepted=this.read(seed,_state,doc);
            if (this.m.Accepted == null) throw "LOCATION_PILOT_NATIVE_LOOT_DOCUMENT";
        }
        _state.Flow.m.Ctx.Loot=clone this.m.Accepted;
        return true;
    },

    function canStash(_stash)
    {
        local p=this.m.Captured;
        return p == null || p.Items.len() == 0 ||
            (_stash != null && (_stash.isResizable() || _stash.getNumberOfEmptySlots() >= p.Items.len()));
    },

    function writeOwnerItems(_stash)
    {
        if (this.m.ItemsWritten || this.m.Accepted == null || !this.canStash(_stash)) return false;
        this.m.ItemsWritten=true;
        if (this.m.Captured != null)
            foreach(item in this.m.Captured.Items)
                if (_stash.add(item) == null) throw "LOCATION_PILOT_NATIVE_LOOT_STASH";
        return true;
    }
};
