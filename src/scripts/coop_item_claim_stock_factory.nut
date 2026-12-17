// GOG 1.5.0.15 trophy QA catalogue with stock field validation. The role
// must have verified the game package; this is not a general mod-data codec.
this.coop_item_claim_stock_factory <- {
    // Relative stock path, exact ID/name, condition max, variant, base value,
    // type witness: [min damage,max damage,armor multiplier,direct multiplier, fatigue].
    Profiles=[
        ["weapons/wooden_stick","weapon.wooden_stick","Wooden Stick",32,0,35,[15,25,0.5,0.4,-6]],
        ["weapons/knife","weapon.knife","Knife",32,0,30,[15,25,0.5,0.2,0]],
        ["weapons/militia_spear","weapon.militia_spear","Militia Spear",48,0,180,[25,30,0.9,0.25,-6]],
        ["weapons/woodcutters_axe","weapon.woodcutters_axe","Woodcutter's Axe",48,0,400,[35,70,1.25,0.4,-14]],
        ["ammo/quiver_of_bolts","ammo.bolts","Quiver of Bolts",1,0,35,null],
        ["armor/ragged_surcoat","armor.body.rugged_surcoat","Rugged Surcoat",55,20,100,-6],
        ["armor/padded_surcoat","armor.body.padded_surcoat","Padded Surcoat",50,14,90,-4],
        ["helmets/aketon_cap","armor.head.aketon_cap","Aketon Cap",40,21,70,-1],
        ["helmets/open_leather_cap","armor.head.open_leather_cap","Open Leather Cap",40,0,60,-2]
    ],
    m={ Create=null, Io=null, Const=null, ByPath=null, ByID=null, Instances=null, New=null, Next=0, Refusal="none" },

    function configure(_marker,_create,_io,_const)
    {
        if(_marker!="BB-COOP-ITEM-CLAIM-STOCK-GOG-15015-QA-1") return false;
        return this.configureStock(_create,_io,_const);
    },

    function configureLive(_create,_io,_const,_verifiedStock)
    {
        if(typeof _verifiedStock!="function" || _verifiedStock()!=true) return false;
        return this.configureStock(_create,_io,_const);
    },

    function configureStock(_create,_io,_const)
    {
        if(this.m.Create!=null || typeof _create!="function" || _io==null || _const==null) return false;
        try
        {
            if(typeof _const.Items.ItemType.Named!="integer" || _const.Items.ItemType.Named<=0 ||
                typeof _const.Items.ItemType.Legendary!="integer" || _const.Items.ItemType.Legendary<=0 ||
                typeof _const.Items.AmmoType.Bolts!="integer" || typeof _const.ItemSlot.None!="integer")
                return false;
        }
        catch(_) { return false; }
        local paths={}, ids={};
        foreach(p in this.Profiles)
        {
            paths["scripts/items/"+p[0]] <- p;
            ids[p[1]] <- p;
        }
        this.m.Create=_create; this.m.Io=_io; this.m.Const=_const;
        this.m.ByPath=paths; this.m.ByID=ids; this.m.Instances={}; this.m.New={};
        return true;
    },

    // Use this exact type order on BOTH isolated roles. Do not mix the
    // experimental generic ITL1 prototype with this native QA profile.
    function configureCodec(_codec)
    {
        if(this.m.Create==null || _codec==null || _codec.m.Ready) return false;
        local paths=[];
        foreach(p in this.Profiles) paths.push(p[0]);
        _codec.Paths=paths;
        // bindenv alone weakly references the receiver on the game VM.
        // Capture the factory across the asynchronous manifest negotiation.
        local owner=this;
        return _codec.configure("BB-COOP-ITEM-TROPHIES-PROTOTYPE-1",
            function(path){return owner.factory(path);},
            function(item){return owner.sense(item);},
            function(item,hp,ammo){return owner.write(item,hp,ammo);});
    },

    function key(_item)
    {
        local s=_item.getInstanceID();
        if(typeof s!="string" || s.len()<1 || s.len()>20 || s=="0" || s=="-0") return null;
        local start=s[0]==45 ? 1 : 0;
        if(start>=s.len() || (s[start]==48 && s.len()-start!=1)) return null;
        for(local i=start;i<s.len();++i) if(s[i]<48 || s[i]>57) return null;
        return s;
    },

    function exactCondition(_h)
    {
        if((typeof _h!="float" && typeof _h!="integer") || !(_h>=0 && _h<=300)) return null;
        local n=(_h*100.0+0.5).tointeger();
        return n/100.0==_h ? n : null;
    },

    function sensesStock(_item)
    {
        if(_item==null || this.m.Create==null) return null;
        try
        {
            local id=_item.getID();
            this.m.Refusal=id+":identity";
            if(!(id in this.m.ByID)) return null;
            local p=this.m.ByID[id], path="scripts/items/"+p[0], classHash=_item.ClassNameHash;
            local entry=this.m.Io.scriptFilenameByHash(classHash), magic=_item.getMagicNumber();
            if(typeof classHash!="integer" || classHash==0 ||
                (entry!=path && entry!=path+".nut" && entry!=path+".cnut") ||
                this.m.Io.scriptHashByFilename(entry)!=classHash ||
                _item.isItemType(this.m.Const.Items.ItemType.Named) ||
                _item.isItemType(this.m.Const.Items.ItemType.Legendary) ||
                _item.getName()!=p[2] || _item.getVariant()!=p[4] ||
                typeof magic!="integer" || (p[6]==null ? magic!=0 : magic<1 || magic>100) ||
                _item.getPriceMult()!=1.0 ||
                _item.m.Value!=p[5] || _item.isSold() || _item.isBought()) return null;

            this.m.Refusal=id+":condition";
            local cap=_item.m.ConditionMax,hp=this.exactCondition(_item.m.Condition),ammo=-1,ammoCap=-1;
            if(cap!=p[3] || hp==null || hp>cap*100) return null;
            this.m.Refusal=id+":witness";
            local witness=p[6], m=_item.m;
            if(typeof witness=="array")
            {
                if(m.RegularDamage!=witness[0] || m.RegularDamageMax!=witness[1] ||
                    m.ArmorDamageMult!=witness[2] || m.DirectDamageMult!=witness[3] ||
                    m.StaminaModifier!=witness[4] || _item.getAmmo()!=0 || _item.getAmmoMax()!=0 ||
                    m.RangeMin!=1 || m.RangeMax!=1) return null;
            }
            else if(witness==null)
            {
                ammo=_item.getAmmo(); ammoCap=_item.getAmmoMax();
                if(_item.getAmmoType()!=this.m.Const.Items.AmmoType.Bolts ||
                    typeof ammo!="integer" || typeof ammoCap!="integer" ||
                    ammoCap!=10 || ammo<0 || ammo>ammoCap) return null;
            }
            else if(m.StaminaModifier!=witness ||
                (p[0].find("armor/")==0 && _item.getUpgrade()!=null)) return null;
            this.m.Refusal=id+":native-instance";
            local key=this.key(_item);
            if(key==null) return null;
            return {ID=id,Name=p[2],Hash=classHash,Raw=key,HP=hp,Cap=p[3]*100,Ammo=ammo,
                AmmoCap=ammoCap,Variant=p[4],Customized=false};
        }
        catch(_) { return null; }
    },

    function sense(_item)
    {
        local x=this.sensesStock(_item);
        if(x==null) return null;
        local key=x.Raw, seen=this.m.Instances;
        if(!(key in seen))
        {
            if(this.m.Next>=256) return null;
            seen[key] <- {Instance=++this.m.Next,Object=_item};
        }
        if(seen[key].Object!=_item) return null;
        x.Instance <- seen[key].Instance;
        return x;
    },

    function factory(_path)
    {
        if(this.m.Create==null || typeof _path!="string" || !(_path in this.m.ByPath) || this.m.Next>=256)
            return null;
        try
        {
            local obj=this.m.Create(_path), row=this.sensesStock(obj);
            if(row==null || row.ID!=this.m.ByPath[_path][1] || row.Raw in this.m.Instances ||
                obj.getContainer()!=null || obj.getCurrentSlotType()!=this.m.Const.ItemSlot.None ||
                this.sense(obj)==null) return null;
            this.m.Refusal="none";
            this.m.New[row.Raw] <- {Object=obj,Written=false};
            return obj;
        }
        catch(_) { return null; }
    },

    // Writes only our own newly allocated detached object, once. This method
    // cannot update a trophy captured from the host or ordinary inventory.
    function write(_item,_hp,_ammo)
    {
        local row=this.sensesStock(_item);
        if(row==null || !(row.Raw in this.m.New) || typeof _hp!="integer" || _hp<0 || _hp>row.Cap ||
            typeof _ammo!="integer" || (row.AmmoCap<0 ? _ammo!=-1 : _ammo<0 || _ammo>row.AmmoCap))
            return false;
        local grant=this.m.New[row.Raw];
        if(grant.Object!=_item || grant.Written || _item.getContainer()!=null ||
            _item.getCurrentSlotType()!=this.m.Const.ItemSlot.None) return false;
        grant.Written=true;
        try {
            _item.setCondition(_hp/100.0);
            if(_ammo>=0) _item.setAmmo(_ammo);
            local after=this.sensesStock(_item);
            return after!=null && after.HP==_hp && after.Ammo==_ammo && after.Variant==row.Variant &&
                after.Raw==row.Raw && _item.getContainer()==null;
        } catch(_) { return false; }
    }
};
