// Fresh field location for a previously accepted neutral patrol, without
// siege structures. Reuses the existing co-op roster projection and
// native troop spawn ordering. World retirement and relations are separate.
this.coop_guest_neutral_field_scene <- this.inherit("scripts/scenarios/tactical/coop_location_siege_scene", {
    m={ FieldTile=null, Admission=null, QaPlayerFirst=false, QaGuestEdge=false, QaGuestCompanyEdge=false },

    function configureField(field,tile,catalog,admission,role,a,b,qaPlayerFirst=false,qaGuestEdge=false,qaGuestCompanyEdge=false,guestDefense=false)
    {
        if(this.m.Admission!=null || typeof field!="table" || tile==null || typeof catalog!="table" ||
            typeof admission!="table" || admission.Role!=role || admission.Authority!="party_B" ||
            admission.Opponent!=field.Opponent || tile.Coords.X!=field.X || tile.Coords.Y!=field.Y ||
            tile.TacticalType!=field.Terrain || !tile.IsDiscovered ||
            typeof field.Serial!="integer" || field.Serial<1 || field.Serial>999999999 ||
            typeof field.Night!="bool") return false;
        if(guestDefense && (role!="party_B" || typeof a!="array" || a.len()!=0 ||
            qaPlayerFirst || qaGuestEdge || qaGuestCompanyEdge || !("Kind" in admission) ||
            admission.Kind!="npc_guest_defense" || !("Defending" in field) || field.Defending!="party_B")) return false;
        local codec=this.new("scripts/coop_encounter_snapshot");
        if(typeof admission.Encounter!="string" || admission.Encounter=="0" ||
            !codec.boundedDecimal(admission.Encounter,"18446744073709551615")) return false;
        local troops=this.new("scripts/coop_hostile_troop_manifest").decode(field.Opponents,field.Opponent,catalog);
        if(troops==null) return false;
        local plan={Offer=admission.Encounter,Kind=guestDefense?"guest_stock_defense":"neutral_stock_field",Opponent=field.Opponent,
            X=field.X,Y=field.Y,Terrain=field.Terrain,Night=field.Night,Troops=troops};
        if(!this.configure(plan,field.Seed,role,a,b)) return false;
        this.m.FieldTile=tile;
        this.m.Admission=admission.Encounter;
        this.m.QaPlayerFirst=qaPlayerFirst==true;
        this.m.QaGuestEdge=qaGuestEdge==true;
        this.m.QaGuestCompanyEdge=qaGuestCompanyEdge==true;
        return true;
    },

    // Verified stock alias on both clients: the campaign lists this archer
    // under the shared company troop type, while its exact tactical class
    // initializes the distinct ranged type. Never apply the alias to any
    // other script or to an arbitrary mismatch.
    function partyTile(terrain,company,slot,original)
    {
        if(!this.m.QaGuestEdge || company!="party_B" || (!this.m.QaGuestCompanyEdge && slot!=1)) return original;
        // The single-actor probe must walk to the edge; older whole-company
        // fixtures still start on the edge. Ordinary campaigns are unchanged.
        for(local i=0;i<terrain.Height/2-1;++i)
        {
            local y=terrain.Height/2+i, x=this.m.QaGuestCompanyEdge?0:1, t=this.Tactical.getTileSquare(x,y);
            if(!this.m.QaGuestCompanyEdge && t!=null)
            {
                local reachable=false;
                for(local d=0;d<6;++d)
                    if(t.hasNextTile(d))
                    {
                        local border=t.getNextTile(d);
                        if(border.SquareCoords.X==0 && border.IsEmpty && border.Type!=this.Const.Tactical.TerrainType.Impassable)
                            reachable=true;
                    }
                if(!reachable) continue;
            }
            if(t!=null && t.IsEmpty && t.Type!=this.Const.Tactical.TerrainType.Impassable)
                return t.SquareCoords;
        }
        return null;
    }

    function prepareTurnOrder()
    {
        if(!this.m.QaPlayerFirst) return;
        // Test the two player turns independently of wild/stock enemy AI.
        // Leave the normal entry and all campaign actor properties intact.
        foreach(row in this.m.Rows)
        {
            row.Actor.getBaseProperties().Initiative=row.Slot==1 ?
                (row.Company=="party_A"?300:(this.m.QaGuestEdge?301:299)) : 90-row.Slot;
            if(this.m.QaGuestCompanyEdge && row.Company=="party_B")
                row.Actor.getBaseProperties().Initiative=1000-40*row.Slot;
            row.Actor.getSkills().update();
        }
        foreach(row in this.m.Enemies)
        {
            row.Actor.getBaseProperties().Initiative=10;
            row.Actor.getSkills().update();
        }
    },

    function acceptsLiveType(d,actual)
    {
        if(d.Script=="scripts/entity/tactical/humans/mercenary_ranged" && d.Type==47)
            return actual==48;
        return actual==d.Type;
    },

    function prepareDefenders(_map,_terrain)
    {
        local p=this.m.Plan;
        if(p==null || _terrain==null || _terrain.Places.len()!=p.Troops.len()) return null;
        local rows=[];
        foreach(i,d in p.Troops)
        {
            local cell=_terrain.Places[i], t=this.Tactical.getTileSquare(cell.X,cell.Y);
            if(t==null || !t.IsEmpty || t.ID!=cell.Tile) return null;
            this.Math.seedRandomString("BB-NEUTRAL-FIGHTER:"+this.m.Seed+":"+this.m.Admission+":"+(i+1));
            local a=this.Tactical.spawnEntity(d.Script,cell.X,cell.Y-cell.X/2);
            if(a==null || !a.isAlive() || !a.isPlacedOnMap() || a.getTile().ID!=cell.Tile) return null;
            a.setFaction(this.Const.Faction.Bandits);
            if(d.Script=="scripts/entity/tactical/wardog")
            {
                if(d.Variant!=0) return null;
                // Stock animals do not use the soldier equipment roll.
            }
            else
            {
                if(d.Variant!=0) a.makeMiniboss();
                a.assignRandomEquipment();
            }
            if(p.Night && a.getBaseProperties().IsAffectedByNight)
                a.getSkills().add(this.new("scripts/skills/special/night_effect"));
            a.getSkills().update();
            rows.push({Slot=i+1,Actor=a,Declared=d});
        }
        return rows;
    },

    function prepareBattlefield(_map)
    {
        local p=this.m.Plan,t=this.m.FieldTile;
        if(p==null || t==null || this.m.Admission==null || t.TacticalType!=p.Terrain ||
            t.Coords.X!=p.X || t.Coords.Y!=p.Y) return null;
        local names=this.Const.World.TerrainTacticalTemplate;
        if(p.Terrain<1 || p.Terrain>=names.len() || names[p.Terrain]=="") return null;
        local g=this.MapGen.get(names[p.Terrain]);
        if(g==null) return null;
        local w=g.getMinX(),h=g.getMinY();
        if(w<20 || h<20 || w>96 || h>96) return null;
        local props=this.Const.Tactical.CombatInfo.getClone();
        props.Tile=t;
        props.TerrainTemplate=names[p.Terrain];
        props.IsAttackingLocation=false;
        this.Math.seedRandomString("BB-NEUTRAL-FIELD:"+this.m.Seed+":"+this.m.Admission+":"+
            p.X+":"+p.Y+":"+p.Terrain);
        this.Tactical.resizeScene(w,h);
        g.fill({X=0,Y=0,W=w,H=h},props);
        local places=[], digest=0;
        for(local x=0;x<w;++x)
            for(local y=0;y<h;++y)
            {
                local tile=this.Tactical.getTileSquare(x,y);
                if(tile==null) return null;
                local free=tile.IsEmpty && tile.Type!=this.Const.Tactical.TerrainType.Impassable;
                digest=(digest*31+tile.Type*17+tile.Level*7+(free?1:0))%65521;
                if(free && x>=w/2 && x<w-2 && y>1 && y<h-2)
                {
                    local dx=x-(w-7),dy=y-h/2;
                    places.push({X=x,Y=y,Tile=tile.ID,Dist=(dx<0?-dx:dx)+(dy<0?-dy:dy)});
                }
            }
        places.sort(function(a,b){
            if(a.Dist!=b.Dist) return a.Dist<b.Dist?-1:1;
            if(a.X!=b.X) return a.X<b.X?-1:1;
            return a.Y==b.Y?0:(a.Y<b.Y?-1:1);
        });
        if(places.len()<p.Troops.len()) return null;
        return {Width=w,Height=h,TerrainDigest=digest,Places=places.slice(0,p.Troops.len())};
    }
});