// Catalogue-backed resale item codec; the remote row never supplies a path.
// Unsupported or modified stock stays local rather than being approximated.
this.coop_market_item_codec <- {
    m={Create=null,Defs=null,ByID=null,Refusal=null},
    Paths=["weapons/militia_spear","weapons/knife","weapons/woodcutters_axe","ammo/quiver_of_bolts",
           "armor/ragged_surcoat","armor/padded_surcoat"],

    function identify(_item)
    {
        if(_item==null) {this.m.Refusal="null"; return null;}
        // The game resolves inherited member storage on access, but its
        // membership test can omit inherited slots.
        local h=null, cap=null, value=null, mult=null, upgrade=null;
        try { h=_item.m.Condition; cap=_item.m.ConditionMax; }
        catch(e) {this.m.Refusal="condition-slot"; return null;}
        try { value=_item.m.Value; }
        catch(e) {this.m.Refusal="base-value-slot"; return null;}
        try { mult=_item.getPriceMult(); }
        catch(e) {this.m.Refusal="price-multiplier"; return null;}
        try { upgrade=_item.m.Upgrade; } catch(e) {}
        if((typeof h!="integer" && typeof h!="float") || (typeof cap!="integer" && typeof cap!="float") ||
            !(h>=0 && cap>=h && cap<=300)) {this.m.Refusal="condition-range"; return null;}
        local hp=(h*1000.0+0.5).tointeger(), capInt=(cap*1000.0+0.5).tointeger();
        if(hp/1000.0!=h || capInt/1000.0!=cap) {this.m.Refusal="condition-precision"; return null;}
        local ammo=-1, ammoCap=-1;
        try { ammo=_item.getAmmo(); ammoCap=_item.getAmmoMax(); } catch(e) {}
        // Vanilla melee weapons expose both methods, but report a zero-capacity magazine.
        if(ammo==0 && ammoCap==0) {ammo=-1; ammoCap=-1;}
        if(typeof ammo!="integer" || typeof ammoCap!="integer" ||
            !((ammo==-1 && ammoCap==-1) || (ammo>=0 && ammo<=ammoCap && ammoCap<=100)) ||
            upgrade!=null || value==null) {this.m.Refusal="ammo-or-value"; return null;}
        // getValue() includes current durability; compare the base value instead.
        return {ID=_item.getID(),HP=hp,Cap=capInt,Ammo=ammo,AmmoCap=ammoCap,Variant=_item.getVariant(),
                Value=value,Mult=mult,Name=_item.getName()};
    },
    function configure(_factory)
    {
        if(this.m.Create!=null || typeof _factory!="function") return false;
        local defs=[], byID={};
        foreach(path in this.Paths)
        {
            local x=this.identify(_factory("scripts/items/"+path));
            if(x==null || x.ID in byID) {this.m.Refusal=path+":"+(x==null ? this.m.Refusal : "duplicate-id"); return false;}
            byID[x.ID] <- defs.len();
            defs.push(x);
        }
        this.m.Create=_factory; this.m.Defs=defs; this.m.ByID=byID;
        return true;
    },
    function canonicalIdentity(_x,_base)
    {
        return _x.ID==_base.ID && _x.Cap==_base.Cap && _x.AmmoCap==_base.AmmoCap &&
            _x.Value==_base.Value && _x.Mult==_base.Mult && _x.Variant==_base.Variant && _x.Name==_base.Name;
    },
    function encode(_item)
    {
        if(this.m.Create==null) return null;
        local row=this.identify(_item);
        if(row==null || !(row.ID in this.m.ByID)) return null;
        local type=this.m.ByID[row.ID];
        if(!this.canonicalIdentity(row,this.m.Defs[type])) return null;
        return "MR1,"+(type+1)+","+row.HP+","+row.Ammo;
    },
    function uint(_s,_cap)
    {
        if(typeof _s!="string" || _s.len()<1 || _s.len()>6 || (_s.len()>1 && _s[0]==48)) return null;
        foreach(c in _s) if(c<48 || c>57) return null;
        local n=_s.tointeger();
        return n<=_cap ? n : null;
    },
    function build(_row)
    {
        if(this.m.Create==null || typeof _row!="string" || _row.len()>30 || _row.find("MR1,")!=0) return null;
        local a=_row.find(",",4), b=a==null ? null : _row.find(",",a+1);
        if(a==null || b==null || _row.find(",",b+1)!=null) return null;
        local type=this.uint(_row.slice(4,a),this.Paths.len());
        if(type==null || type==0) return null;
        local canonical=this.m.Defs[type-1], hp=this.uint(_row.slice(a+1,b),canonical.Cap);
        local rawAmmo=_row.slice(b+1), ammo=rawAmmo=="-1" ? -1 : this.uint(rawAmmo,100);
        if(hp==null || ammo==null || (canonical.AmmoCap==-1 ? ammo!=-1 : ammo<0 || ammo>canonical.AmmoCap)) return null;
        local item=this.m.Create("scripts/items/"+this.Paths[type-1]);
        if(item==null) return null;
        item.setCondition(hp/1000.0);
        if(ammo>=0) item.setAmmo(ammo);
        item.setSold(true);
        return this.encode(item)==_row ? item : null;
    }
};
