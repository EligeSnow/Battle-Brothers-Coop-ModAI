// Opt-in source-only item trophies prototype. No native stash or network
// writes: a caller must transport/authenticate the document and commit both
// prepared shares together only after both clients confirm capacity.
this.coop_item_trophy_split <- {
    m={ Ready=false, Factory=null, Sense=null, Write=null, Catalog=null, ByID=null, Prepared=null },
    Paths=[
        "weapons/wooden_stick",
        "weapons/knife",
        "weapons/militia_spear",
        "weapons/woodcutters_axe",
        "weapons/light_crossbow",
        "shields/wooden_shield",
        "ammo/quiver_of_bolts",
        "armor/ragged_surcoat",
        "armor/padded_surcoat",
        "helmets/aketon_cap",
        "helmets/open_leather_cap"
    ],

    function decimal( _s, _cap )
    {
        if (typeof _s != "string" || _s.len() == 0 || _s.len() > _cap.len() ||
            (_s.len() > 1 && _s[0] == 48)) return false;
        local match=_s.len() == _cap.len(), lower=!match;
        for (local i=0;i<_s.len();++i)
        {
            if (_s[i] < 48 || _s[i] > 57) return false;
            if (match && !lower)
            {
                if (_s[i] > _cap[i]) return false;
                if (_s[i] < _cap[i]) lower=true;
            }
        }
        return true;
    },

    function fields( _s, _delimiter )
    {
        local a=[], start=0;
        for (local i=0;i<_s.len();++i)
            if (_s[i] == _delimiter)
            {
                a.push(_s.slice(start,i));
                start=i+1;
            }
        a.push(_s.slice(start));
        return a;
    },

    function scope( _seed, _battle, _site )
    {
        return this.decimal(_seed,"18446744073709551615") && _seed!="0" &&
            this.decimal(_battle,"18446744073709551615") && _battle!="0" &&
            this.decimal(_site,"2147483647") && _site!="0";
    },

    function measured( _x )
    {
        if (typeof _x != "table") return false;
        foreach (n in ["HP","Cap","Ammo","AmmoCap","Variant","Hash","Instance"])
            if (!(n in _x) || typeof _x[n] != "integer") return false;
        return "ID" in _x && typeof _x.ID == "string" && _x.ID.len() > 0 && _x.ID.len() <= 64 &&
            "Name" in _x && typeof _x.Name == "string" && _x.Name.len() > 0 &&
            "Customized" in _x && _x.Customized == false && _x.Instance > 0 && _x.Hash != 0 &&
            _x.HP >= 0 && _x.Cap >= _x.HP && _x.Cap <= 300000 &&
            _x.Variant >= 0 && _x.Variant <= 255 &&
            ((_x.Ammo == -1 && _x.AmmoCap == -1) ||
             (_x.AmmoCap > 0 && _x.AmmoCap <= 100 && _x.Ammo >= 0 && _x.Ammo <= _x.AmmoCap));
    },

    function sameType( _a, _b )
    {
        // Only canonical stock variants proven by the local constructor.
        // No named/altered objects, upgrades, or new variant indices.
        return _a.ID==_b.ID && _a.Hash==_b.Hash && _a.Name==_b.Name && _a.Cap==_b.Cap &&
            _a.AmmoCap==_b.AmmoCap && _a.Variant==_b.Variant;
    },

    function configure( _marker, _factory, _sense, _write )
    {
        if (this.m.Ready || _marker != "BB-COOP-ITEM-TROPHIES-PROTOTYPE-1" ||
            typeof _factory != "function" || typeof _sense != "function" || typeof _write != "function")
            return false;
        local catalog=[], byId={};
        foreach (i,path in this.Paths)
        {
            // Path never comes from a peer, including in materialize().
            local proto=_factory("scripts/items/"+path), model=proto == null ? null : _sense(proto);
            if (!this.measured(model) || model.ID in byId) return false;
            catalog.push(model);
            byId[model.ID] <- i;
        }
        this.m.Factory=_factory; this.m.Sense=_sense; this.m.Write=_write;
        this.m.Catalog=catalog; this.m.ByID=byId; this.m.Prepared={}; this.m.Ready=true;
        return true;
    },

    function capture( _items )
    {
        if (!this.m.Ready || typeof _items != "array" || _items.len() > 32) return null;
        local rows=[], objects=[], seen={};
        foreach (item in _items)
        {
            local x=item == null ? null : this.m.Sense(item);
            if (!this.measured(x) || !(x.ID in this.m.ByID) || x.Instance in seen) return null;
            local slot=this.m.ByID[x.ID], proto=this.m.Catalog[slot];
            if (!this.sameType(x,proto)) return null;
            seen[x.Instance] <- true;
            rows.push({ Serial=rows.len()+1, Type=slot+1, HP=x.HP, Cap=x.Cap,
                        Ammo=x.Ammo, AmmoCap=x.AmmoCap, Variant=x.Variant });
            objects.push(item);
        }
        return { Rows=rows, Objects=objects };
    },

    function validRow( _x, _serial )
    {
        if (typeof _x != "table") return false;
        foreach (n in ["Serial","Type","HP","Cap","Ammo","AmmoCap","Variant"])
            if (!(n in _x) || typeof _x[n] != "integer") return false;
        if (_x.Serial != _serial || _x.Type < 1 || _x.Type > this.m.Catalog.len()) return false;
        local p=this.m.Catalog[_x.Type-1];
        return _x.Cap==p.Cap && _x.HP>=0 && _x.HP<=p.Cap &&
            _x.AmmoCap==p.AmmoCap && _x.Variant==p.Variant &&
            (_x.AmmoCap==-1 ? _x.Ammo==-1 : _x.Ammo>=0 && _x.Ammo<=_x.AmmoCap);
    },

    function encode( _seed, _battle, _site, _rows )
    {
        if (!this.m.Ready || !this.scope(_seed,_battle,_site) ||
            typeof _rows != "array" || _rows.len()>32) return null;
        local out="ITL1;seed="+_seed+";battle="+_battle+";site="+_site+";items=";
        if (_rows.len()==0) return out+"-";
        foreach (i,x in _rows)
        {
            if (!this.validRow(x,i+1)) return null;
            out += (i==0 ? "" : ":")+x.Serial+","+x.Type+","+x.HP+","+x.Cap+","+
                x.Ammo+","+x.AmmoCap+","+x.Variant;
        }
        return out.len() <= 1200 ? out : null;
    },

    function decode( _seed, _battle, _site, _wire )
    {
        if (!this.m.Ready || !this.scope(_seed,_battle,_site) ||
            typeof _wire != "string" || _wire.len()>1200) return null;
        local f=this.fields(_wire,59);
        if (f.len()!=5 || f[0]!="ITL1" || f[1]!="seed="+_seed || f[2]!="battle="+_battle ||
            f[3]!="site="+_site || f[4].find("items=")!=0) return null;
        local rows=[], encoded=f[4].slice(6);
        if (encoded=="-") return rows;
        local a=this.fields(encoded,58), caps=["32",this.Paths.len().tostring(),"300000","300000","100","100","255"];
        if (a.len()>32) return null;
        foreach (s in a)
        {
            local x=this.fields(s,44);
            if (x.len()!=7) return null;
            foreach (i,v in x)
                if (!((i==4 || i==5) && v=="-1") && !this.decimal(v,caps[i])) return null;
            rows.push({Serial=x[0].tointeger(),Type=x[1].tointeger(),HP=x[2].tointeger(),Cap=x[3].tointeger(),
                       Ammo=x[4].tointeger(),AmmoCap=x[5].tointeger(),Variant=x[6].tointeger()});
        }
        return this.encode(_seed,_battle,_site,rows)==_wire ? rows : null;
    },

    function owner( _battle, _serial )
    {
        // Alternate the odd remainder without casting an unsigned 64-bit ID.
        return (_battle[_battle.len()-1]-48+_serial)%2==0 ? "party_A" : "party_B";
    },

    function matches( _x, _row )
    {
        return this.measured(_x) && this.sameType(_x,this.m.Catalog[_row.Type-1]) &&
            _x.HP==_row.HP && _x.Ammo==_row.Ammo;
    },

    // The grant is supplied only by the authenticated host protocol.
    // Preparation does not debit an inventory or touch the final stash.
    function prepareGranted( _seed, _battle, _site, _wire, _role, _grant, _capacity, _host=null )
    {
        local rows=this.decode(_seed,_battle,_site,_wire);
        if (rows==null || (_role!="party_A" && _role!="party_B") || typeof _grant!="table" ||
            typeof _capacity!="integer" || _capacity<1 || (_role=="party_A") != (_host!=null)) return null;
        local board=_seed+":"+_battle+":"+_site;
        foreach (n in ["Board","Role","Serial","Nonce","Token","Code"])
            if (!(n in _grant)) return null;
        if (_grant.Board!=board || _grant.Role!=_role || _grant.Code!="GRANTED" ||
            typeof _grant.Serial!="integer" || _grant.Serial<1 || _grant.Serial>rows.len() ||
            typeof _grant.Nonce!="integer" || _grant.Nonce<1 ||
            _grant.Token!=board+":"+_role+":"+_grant.Serial+":"+_grant.Nonce) return null;
        local row=rows[_grant.Serial-1], obj=null, token=_grant.Token;
        if (token in this.m.Prepared)
        {
            local prior=this.m.Prepared[token];
            if (prior.Wire!=_wire || prior.Share.Role!=_role || prior.Share.Serial!=row.Serial) return null;
            // Allocate an item at most once per authenticated grant even if
            // the receiver's prepare packet or response is retried.
            return this.matches(this.m.Sense(prior.Share.Object),row) ? clone prior.Share : null;
        }
        if (this.m.Prepared.len()>=128) return null;
        if (_host!=null)
        {
            if (typeof _host!="table" || !("Rows" in _host) || !("Objects" in _host) ||
                this.encode(_seed,_battle,_site,_host.Rows)!=_wire ||
                typeof _host.Objects!="array" || _host.Objects.len()!=rows.len()) return null;
            obj=_host.Objects[_grant.Serial-1];
        }
        else
        {
            obj=this.m.Factory("scripts/items/"+this.Paths[row.Type-1]);
            local before=obj==null ? null : this.m.Sense(obj);
            if (!this.measured(before) || !this.sameType(before,this.m.Catalog[row.Type-1]) ||
                !this.m.Write(obj,row.HP,row.Ammo)) return null;
        }
        local proof=obj==null ? null : this.m.Sense(obj);
        if (!this.matches(proof,row)) return null;
        local share={ Role=_role, Serial=row.Serial, Ticket=token, Object=obj };
        this.m.Prepared[token] <- {Wire=_wire,Share=share};
        return clone share;
    },

    function prepare( _seed, _battle, _site, _wire, _role, _capacity, _host=null )
    {
        local rows=this.decode(_seed,_battle,_site,_wire);
        if (rows==null || (_role!="party_A" && _role!="party_B") || typeof _capacity!="integer" ||
            _capacity<0 || (_role=="party_A") != (_host!=null)) return null;
        if (_host!=null && (this.encode(_seed,_battle,_site,_host.Rows)!=_wire ||
            typeof _host.Objects!="array" || _host.Objects.len()!=rows.len())) return null;
        local owned=[];
        foreach (i,row in rows) if (this.owner(_battle,row.Serial)==_role) owned.push(i);
        // No allocations and no writes on insufficient capacity.
        if (owned.len()>_capacity) return null;
        local prepared=[], seen={};
        foreach (i in owned)
        {
            local row=rows[i], obj=null;
            if (_host!=null) obj=_host.Objects[i]; // Preserve original host instances.
            else
            {
                obj=this.m.Factory("scripts/items/"+this.Paths[row.Type-1]);
                local before=obj==null ? null : this.m.Sense(obj);
                if (!this.measured(before) || !this.sameType(before,this.m.Catalog[row.Type-1]) ||
                    !this.m.Write(obj,row.HP,row.Ammo)) return null;
            }
            local proof=obj==null ? null : this.m.Sense(obj);
            if (!this.matches(proof,row) || proof.Instance in seen) return null;
            seen[proof.Instance] <- true;
            prepared.push({ Ticket=_battle+":"+_site+":"+row.Serial, Serial=row.Serial, Object=obj });
        }
        return { Role=_role, Items=prepared, Wire=_wire };
    }
};
