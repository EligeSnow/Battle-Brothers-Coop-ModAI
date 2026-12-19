// Standalone QA scene: 8 local + 8 guest fighters, 16 stock NPCs.
// Never use this scenario in the ordinary campaign or the release installer.
this.coop_qa_battle_batch_scene <- this.inherit("scripts/scenarios/tactical/scenario_template", {
    m={ Plan=null, Rows=null, Enemies=null, EnemyWitness=null, Steps=null, Multi=false },

    function configure(plan){ this.m.Plan=plan; },
    function getQARows(){ return this.m.Rows; },
    function getQAEnemy(){ return this.m.Enemies==null ? null : this.m.Enemies[0].Actor; },

    // Resolve all native tiles before any actor or object is modified.
    function deployment(steps,w,h)
    {
        if(w<23 || h<23) return null;
        local used={}, result=[];
        for(local i=0;i<16;++i)
        {
            local player=this.Tactical.getTileSquare(4+(i%4)*5,4+(i/4)*5);
            if(player==null || player.ID in used || !player.IsEmpty) return null;
            local target=null, dirFound=null;
            for(local dir=0;dir<6;++dir)
            {
                local spot=player;
                local ok=true;
                for(local hops=0;hops<steps[i].Spec.Range;++hops)
                {
                    if(!spot.hasNextTile(dir)){ok=false;break;}
                    spot=spot.getNextTile(dir);
                    if(spot==null || !spot.IsEmpty || spot.Level!=player.Level || spot.ID in used){ok=false;break;}
                }
                if(ok && spot!=null && player.getDistanceTo(spot)==steps[i].Spec.Range)
                {
                    target=spot;dirFound=dir;break;
                }
            }
            if(target==null || dirFound==null) return null;
            used[player.ID]<-true;used[target.ID]<-true;
            result.push({Player=player,Target=target});
        }
        return result;
    },

    function buildActor(script,cell,step)
    {
        local p=cell.SquareCoords;
        cell.removeObject();
        local unit=this.Tactical.spawnEntity(script,p.X,p.Y-p.X/2);
        if(unit==null || !unit.isAlive() || !unit.isPlacedOnMap() || unit.getTile().ID!=cell.ID)
            throw "BB_COOP_BATCH_SPAWN_REFUSED";
        if(step.Owner!="enemy")
        {
            unit.setFaction(this.Const.Faction.Player);
            unit.setScenarioValues();
        }
        else unit.setFaction(this.Const.Faction.Bandits);
        local props=unit.getBaseProperties(), items=unit.getItems();
        props.Initiative=step.Initiative;
        props.MeleeSkill=95;
        props.Hitpoints=180;
        items.clear();
        local weapon=this.new("scripts/items/"+step.Spec.Weapon);
        if(weapon==null || !items.equip(weapon)) throw "BB_COOP_BATCH_WEAPON_REFUSED:"+step.Spec.Weapon;
        local armor=this.new("scripts/items/armor/mail_hauberk"), helm=this.new("scripts/items/helmets/closed_flat_top_helmet");
        if(armor==null || helm==null || !items.equip(armor) || !items.equip(helm)) throw "BB_COOP_BATCH_ARMOR_REFUSED";
        if(this.m.Multi)
        {
            props.ActionPoints=24;
            props.Stamina=190;
            props.Hitpoints=260;
            local s=step.Spec;
            local steps=[];
            if(s.Range==2)
            {
                if(!items.addToBag(this.new("scripts/items/accessory/poison_item"),0))
                    throw "BB_COOP_BATCH_QA_BAG";
                steps.push({Skill="actives.coat_with_poison",Mode="SELF",Witness="effects.poison_coat",Bag=true});
            }
            else if(s.Weapon=="weapons/dagger" || s.Weapon=="weapons/flail" || s.Weapon=="weapons/warhammer")
            {
                if(!items.equip(this.new("scripts/items/shields/wooden_shield")))
                    throw "BB_COOP_BATCH_QA_SHIELD";
                steps.push({Skill="actives.shieldwall",Mode="SELF",Witness="effects.shieldwall"});
            }
            steps.push({Skill=s.Skill,Mode="TARGET",Witness=null});
            local id=step.Owner=="enemy"?step.Slot:step.Target;
            if(id%2==0)
            {
                unit.getSkills().add(this.new("scripts/skills/perks/perk_indomitable"));
                steps.push({Skill="actives.indomitable",Mode="SELF",Witness="effects.indomitable"});
            }
            else
            {
                unit.getSkills().add(this.new("scripts/skills/perks/perk_recover"));
                steps.push({Skill="actives.recover",Mode="SELF",Witness="recover"});
            }
            step.Actions<-steps;
        }
        unit.getSkills().update();
        unit.setHitpoints(this.m.Multi?260:180);
        if(this.m.Multi)
            foreach(a in step.Actions)
                if(unit.getSkills().getSkillByID(a.Skill)==null)
                    throw "BB_COOP_BATCH_NATIVE_SKILL_MISSING:"+a.Skill;
        local skill=unit.getSkills().getSkillByID(step.Spec.Skill);
        if(skill==null) throw "BB_COOP_BATCH_NATIVE_SKILL_MISSING:"+step.Spec.Skill;
        return unit;
    },

    function generate()
    {
        local p=this.m.Plan;
        if(p==null || !("BatchScript" in p) || p.BatchScript!="stock-16" ||
            p.A.len()!=8 || p.B.len()!=8) throw "BB_COOP_BATCH_REVIEWED_ROSTER_REQUIRED";
        this.m.Multi="MultiActions" in p && p.MultiActions;
        this.Math.seedRandomString("BB-QA-STOCK-WEAPON-BATCH-1");
        local planner=this.new("scripts/coop_qa_battle_batch"), catalog=this.new("scripts/coop_qa_battle_batch_stock");
        local steps=planner.compile(catalog.Rows);
        if(steps==null) throw "BB_COOP_BATCH_MATRIX_REFUSED";
        if(typeof p.MapTerrain!="integer" || p.MapTerrain<1 || p.MapTerrain>=this.Const.World.TerrainTacticalTemplate.len())
            throw "BB_COOP_BATCH_TERRAIN_REFUSED";
        local name=this.Const.World.TerrainTacticalTemplate[p.MapTerrain];
        if(name=="") throw "BB_COOP_BATCH_TERRAIN_REFUSED";
        local map=this.MapGen.get(name),w=map.getMinX(),h=map.getMinY();
        this.Tactical.resizeScene(w,h);
        map.fill({X=0,Y=0,W=w,H=h},null);
        // Normalize only this testing arena before any combatant is created.
        // Separately test elevation, obstacles and line of sight on natural maps.
        for(local y=1;y<23 && y<h;++y)
        {
            for(local x=1;x<23 && x<w;++x)
            {
                local lane=this.Tactical.getTileSquare(x,y);
                if(lane==null) throw "BB_COOP_BATCH_QA_TILE_MISSING";
                lane.Level=0;
                lane.removeObject();
            }
        }
        this.logInfo("BB_COOP_BATCH_QA_TERRAIN dims="+w+","+h+" region=flat");
        local deployment=this.deployment(steps,w,h);
        if(deployment==null) throw "BB_COOP_BATCH_NO_NONOVERLAPPING_LANES";
        this.m.Rows=[];this.m.Enemies=[];this.m.EnemyWitness=[];this.m.Steps=steps;
        for(local i=0;i<16;++i)
        {
            local step=steps[i], foe=steps[16+i], tiles=deployment[i];
            local slot=i%8, persona=i<8?p.A[slot]:p.B[slot];
            local actor=this.buildActor("scripts/entity/tactical/player",tiles.Player,step);
            actor.setName(persona.name);
            local enemy=this.buildActor("scripts/entity/tactical/enemies/bandit_raider",tiles.Target,foe);
            this.m.Rows.push({ Company=step.Owner, Slot=step.Slot, WorldActorId=persona.id,
                Actor=actor, Probe=step, Target=enemy });
            local witness={Slot=foe.Slot, Actor=enemy, Probe=foe, Target=actor, Declared={Type=enemy.getType(),Variant=0,Row=i}};
            this.m.Enemies.push(witness);this.m.EnemyWitness.push(witness);
        }
        if(this.m.Rows.len()!=16 || this.m.Enemies.len()!=16) throw "BB_COOP_BATCH_SPAWN_COUNT_REFUSED";
        this.Stash.setLocked(true);
        this.logInfo("BB_COOP_BATCH_NATIVE_SCENE role="+p.Role+" players=16 enemies=16 case=stock-16");
    }
});

