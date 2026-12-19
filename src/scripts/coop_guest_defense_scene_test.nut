function inherit(_p,def){return def;}
dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/scenarios/tactical/coop_location_siege_scene.nut");
dofile("src/scripts/scenarios/tactical/coop_guest_neutral_field_scene.nut");
function need(v,m){if(!v)throw m;}
function scene(){
    local v=clone coop_guest_neutral_field_scene;
    v.m=clone coop_location_siege_scene.m;
    foreach(key,value in coop_guest_neutral_field_scene.m) v.m[key]<-value;
    v.configure<-coop_location_siege_scene.configure;
    v.new<-function(path){
        if(path=="scripts/coop_encounter_snapshot") return clone coop_encounter_snapshot;
        if(path=="scripts/coop_hostile_troop_manifest")return {
            function decode(w,id,c){return w=="HT-exact" && id=="71"?[{Type=1}]:null;}
        };
        throw path;
    };
    return v;
}
local tile={Coords={X=14,Y=27},TacticalType=8,IsDiscovered=true};
local field={Seed="13",Opponent="71",X=14,Y=27,Terrain=8,Serial=1,Night=false,
    Opponents="HT-exact",Defending="party_B"};
local admission={Role="party_B",Authority="party_B",Opponent="71",Encounter="6",Kind="npc_guest_defense"};
local b=[{id=77}], a=[{id=78}], catalog={};
need(!scene().configureField(field,tile,catalog,admission,"party_B",[],b),"normal paired scene still requires host");
need(!scene().configureField(field,tile,catalog,admission,"party_B",a,b,false,false,false,true),
    "defensive scene rejects any host fighter");
need(!scene().configureField(field,tile,catalog,admission,"party_B",[],b,true,false,false,true),
    "defensive scene does not enable special QA initiative");
local wrong=clone admission;wrong.Kind="guest_clicked";
need(!scene().configureField(field,tile,catalog,wrong,"party_B",[],b,false,false,false,true),
    "guest click cannot create defensive scene");
need(!scene().configureField(field,tile,catalog,admission,"party_A",[],b,false,false,false,true),
    "host cannot load guest solo scene");
local def=scene();
need(def.configureField(field,tile,catalog,admission,"party_B",[],b,false,false,false,true) &&
    def.m.B==b && def.m.A.len()==0 && def.m.Plan.Kind=="guest_stock_defense","only B roster present");
local shared=scene();
need(shared.configureField(field,tile,catalog,admission,"party_B",a,b) &&
    shared.m.A==a && shared.m.B==b && shared.m.Plan.Kind=="neutral_stock_field","shared setup unchanged");
print("BB_COOP_GUEST_SOLO_DEFENSE_SCENE=PASS\n");
