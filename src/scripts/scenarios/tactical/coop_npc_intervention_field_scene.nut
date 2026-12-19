// Narrow first live field shape: one stock bandit company versus one noble
// patrol allied to the player. Other alliance shapes require their own map.
this.coop_npc_intervention_field_scene <- this.inherit("scripts/scenarios/tactical/coop_guest_neutral_field_scene",{
    m={Cohort=null},

    function configureIntervention(field,tile,catalog,admission,role,own)
    {
        if(this.m.Admission!=null || typeof field!="table" || tile==null || !tile.IsDiscovered ||
           typeof admission!="table" || admission.Role!=role || admission.Authority!=role ||
           admission.Kind!="npc_stock_intervention" || admission.Opponent!=field.Opponent ||
           typeof own!="array" || own.len()<1 || own.len()>12 ||
           tile.Coords.X!=field.X || tile.Coords.Y!=field.Y || tile.TacticalType!=field.Terrain ||
           typeof field.Night!="bool") return false;
        local c=this.new("scripts/coop_encounter_snapshot");
        foreach(k in [admission.Encounter,field.Seed])
            if(typeof k!="string" || k=="0" || !c.boundedDecimal(k,"18446744073709551615")) return false;
        local q=this.new("scripts/coop_world_npc_battle_field").decode(field.Wire,field.Opponent,catalog);
        if(q==null || q.Parties.len()!=2 || q.Stock!=field.Stock) return false;
        local rows=[], offset={};
        foreach(group in q.Parties)
        {
            if(group.Allied==(group.Id.tostring()==field.Opponent)) return false;
            offset[group.Id]<-rows.len();
            foreach(d in group.Troops)
            {
                if(group.Allied ? d.Script.find("scripts/entity/tactical/humans/noble_")!=0 :
                    d.Script.find("scripts/entity/tactical/enemies/bandit_")!=0) return false;
                local row=clone d;
                row.PartyId<-group.Id; row.Allied<-group.Allied;
                row.StockFaction<-group.Faction;
                rows.push(row);
            }
        }
        local p={Offer=admission.Encounter,Kind="npc_stock_intervention",Opponent=field.Opponent,
            X=field.X,Y=field.Y,Terrain=field.Terrain,Night=field.Night,Troops=rows};
        if(!this.configure(p,field.Seed,role,role=="party_A"?own:[],role=="party_B"?own:[])) return false;
        this.m.FieldTile=tile;this.m.Admission=admission.Encounter;this.m.Cohort=q;
        return true;
    },

    function prepareBattlefield(_map)
    {
        local terrain=this.coop_guest_neutral_field_scene.prepareBattlefield(_map);
        if(terrain==null || this.m.Cohort==null) return null;
        local n=this.m.Plan.Troops.len(), good=[];
        for(local x=terrain.Width/2-2;x>=8;--x)
            for(local y=2;y<terrain.Height-2;++y)
            {
                local t=this.Tactical.getTileSquare(x,y);
                if(t!=null && t.IsEmpty && t.Type!=this.Const.Tactical.TerrainType.Impassable)
                {
                    local dx=(terrain.Width/2-2)-x, dy=y-terrain.Height/2;
                    good.push({X=x,Y=y,Tile=t.ID,Dist=dx+(dy<0?-dy:dy)});
                }
            }
        good.sort(function(a,b){
            if(a.Dist!=b.Dist)return a.Dist<=>b.Dist;
            if(a.X!=b.X)return b.X<=>a.X;
            return a.Y<=>b.Y;
        });
        local positions=[], a=0, b=0;
        foreach(d in this.m.Plan.Troops)
        {
            if(d.Allied)
            {
                if(a>=good.len()) return null;
                positions.push(good[a++]);
            }
            else positions.push(terrain.Places[b++]);
        }
        if(positions.len()!=n) return null;
        terrain.Places=positions;
        return terrain;
    },

    function prepareDefenders(_map,_terrain)
    {
        local roster=this.coop_guest_neutral_field_scene.prepareDefenders(_map,_terrain);
        if(roster==null) return null;
        foreach(row in roster)
        {
            local d=row.Declared, f=d.Allied?this.Const.Faction.NobleHouse:this.Const.Faction.Bandits;
            row.Actor.setFaction(f);
            if(row.Actor.getFaction()!=f || row.Actor.isAlliedWithPlayer()!=d.Allied) return null;
            row.Actor.getSkills().update();
        }
        return roster;
    }
});