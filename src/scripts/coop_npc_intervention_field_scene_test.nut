dofile("src/scripts/coop_guest_neutral_field_scene_test.nut");
dofile("src/scripts/coop_neutral_field_scene_plan.nut");
dofile("src/scripts/coop_world_npc_battle_field.nut");
dofile("src/scripts/scenarios/tactical/coop_npc_intervention_field_scene.nut");
function mk(path){local o=clone getroottable()[path.slice(8)];o.new<-mk;return o;}
local b={ID=34,Variant=0,Row=0,Script="scripts/entity/tactical/enemies/bandit_thug"},
      g={ID=43,Variant=0,Row=0,Script="scripts/entity/tactical/humans/noble_footman"};
local c=mk("scripts/coop_world_npc_battle_field").catalogs({BanditThug=b,Footman=g});
local w="NB1;stock=9;target=17;17,5,0|H,34,0,0,BanditThug|H,34,0,0,BanditThug;18,9,1|N,43,0,0,Footman";
local f={Seed="13",Opponent="17",Stock="9",Wire=w,X=6,Y=-11,Terrain=1,Night=false};
local tile={Coords={X=6,Y=-11},TacticalType=1,IsDiscovered=true};
local cave={function getMinX(){return 30;},function getMinY(){return 24;},function fill(rect,props){}};
function build(role)
{
    local sc=clone coop_npc_intervention_field_scene;
    sc.m=clone coop_npc_intervention_field_scene.m;
    sc.new<-mk;
    sc.Const<-{Faction={NobleHouse=5,Bandits=6}, World={TerrainTacticalTemplate=["","land"]},
        Tactical={TerrainType={Impassable=9},
            CombatInfo={function getClone(){return {Tile=null,TerrainTemplate=null,IsAttackingLocation=true};}}}};
    sc.Math<-{function seedRandomString(s){}};
    sc.MapGen<-{function get(name){return cave;}};
    sc.Tactical<-{function resizeScene(w,h){},
        function getTileSquare(x,y){return {ID=x*24+y,Type=0,Level=0,IsEmpty=true};},
        function spawnEntity(script,x,y){
            local index=x*24+(y+x/2);
            return {F=0,function isAlive(){return true;},function isPlacedOnMap(){return true;},
                function getTile(){return {ID=index};},function setFaction(f){this.F=f;},
                function getFaction(){return this.F;},function isAlliedWithPlayer(){return this.F==5;},
                function assignRandomEquipment(){},function getSkills(){return {function update(){}};}};
        }};
    sc.coop_guest_neutral_field_scene<-{
        function prepareBattlefield(m){return coop_guest_neutral_field_scene.prepareBattlefield.call(sc,m);},
        function prepareDefenders(m,t){return coop_guest_neutral_field_scene.prepareDefenders.call(sc,m,t);}
    };
    return sc;
}
foreach(role in ["party_A","party_B"])
{
    local sc=build(role), a={Role=role,Authority=role,Opponent="17",Kind="npc_stock_intervention",Encounter="72"};
    n(sc.configureIntervention(f,tile,c,a,role,[{}]),"verified role config");
    n((role=="party_A"?sc.m.A:sc.m.B).len()==1 && (role=="party_A"?sc.m.B:sc.m.A).len()==0,"only entering player");
    local p=sc.prepareBattlefield(null);
    n(p!=null && p.Places.len()==3 && p.Places[0].X>=p.Width/2 && p.Places[2].X<p.Width/2 &&
       p.Places[2].X>=8,"separated spawn sides without touching player zone");
    local units=sc.prepareDefenders(null,p);
    n(units!=null && units.len()==3 && units[0].Actor.getFaction()==6 &&
        units[2].Actor.getFaction()==5 && units[2].Actor.isAlliedWithPlayer(),"noble patrol stays allied");
}
local other=build("party_A");
n(!other.configureIntervention(f,tile,c,{Role="party_A",Authority="party_B",Opponent="17",
    Kind="npc_stock_intervention",Encounter="72"},"party_A",[{}]),"wrong authority rejected");
print("BB_COOP_NPC_BATTLE_SEPARATE_TACTICAL_SIDES=PASS\n");