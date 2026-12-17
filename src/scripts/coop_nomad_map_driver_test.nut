dofile("src/scripts/coop_nomad_tactical_parameters_test.nut");
dofile("src/scripts/coop_location_tactical_map.nut");
function worldMap(which)
{
    local m=clone coop_location_tactical_map, calls=[], wh={W=0,H=0};
    local p=clone coop_nomad_tactical_parameters, cm=clone coop_hostile_troop_manifest;
    cm.new <- function(_path){return coop_encounter_snapshot;};
    local o=clone coop_nomad_defender_offer;
    o.new <- function(_path){return cm;};
    p.new <- function(_path){return o;};
    m.new <- function(path){must(path=="scripts/coop_nomad_tactical_parameters","native adapter only");return p;};
    local t={Template=[],Fortification=0,OwnedByFaction=0,ShiftX=0,ShiftY=0,
        CutDownTrees=true,ForceLineBattle=false,AdditionalRadius=0};
    p.Const <- {Tactical={LocationTemplate=t}};
    m.Const <- {Tactical={CombatInfo={function getClone(){return {Tile=null,IsAttackingLocation=false,
        LocationTemplate=null,TerrainTemplate=null};}},Settings={CampRadius=4},TerrainType={Impassable=99}}};
    m.Math <- {function seedRandomString(s){calls.push(s);}};
    function spawn(path,x,y) {
        must(path==coop_hostile_troop_manifest.NomadPaths.NomadOutlaw,"local stock enemy class");
        local ground={ID=x*32+y+x/2}, s={Count=0,function add(_){++this.Count;},function update(){}};
        local a={Faction=0,Armed=false,Night=s, function isAlive(){return true;},function isPlacedOnMap(){return true;},
            function getTile(){return ground;},function setFaction(k){this.Faction=k;},
            function makeMiniboss(){throw "outlaw became a miniboss";},function assignRandomEquipment(){this.Armed=true;},
            function getBaseProperties(){return {IsAffectedByNight=true};},function getSkills(){return this.Night;}};
        return a;
    }
    m.Tactical <- {
        function spawnEntity(path,x,y){return spawn(path,x,y);},
        function resizeScene(w,h){wh.W=w;wh.H=h;calls.push("resize");},
        function getTileSquare(x,y){return {X=x,Y=y,ID=32*x+y,Type=7,Level=0,IsEmpty=x!=21,
            function getDistanceTo(o){return abs(this.X-o.X)+abs(this.Y-o.Y);}};}
    };
    local terrain={function getMinX(){return 32;},function getMinY(){return 32;},
        function fill(rect,properties){must(properties.Tile.Coords.X==25 && properties.IsAttackingLocation,"stock attack props");calls.push("fill");},
        function campify(rect,interior){must(interior.ShiftX==6 && !interior.CutDownTrees,"preserve the desert camp footprint");calls.push("campify");}};
    local tents={function fill(rect,interior){must(interior.OwnedByFaction==which && interior.Template[1]==null,"authentic local faction and no fallback");calls.push("tents");}};
    m.MapGen <- {function get(n){return n=="tactical.desert"?terrain:(n=="tactical.desert_camp"?tents:null);}};
    return {M=m,C=calls,Size=wh};
}
local stock={NomadOutlaw={ID=44,Variant=0,Row=0,Script=coop_hostile_troop_manifest.NomadPaths.NomadOutlaw}};
local codec=clone coop_hostile_troop_manifest;
codec.new <- function(_p){return coop_encounter_snapshot;};
local cat=codec.localCatalog(stock,true);
local o=clone coop_nomad_defender_offer;
o.new <- function(_p){return codec;};
local wire=null;
local a=make("party_A",975), b=make("party_B",476), am=worldMap(975), bm=worldMap(476);
must(open(a) && open(b),"local contract profiles");
must(am.M.generateNomad(a.M,cat,"party_A",wire)==null && am.C.len()==0,"no attempt to paint before acknowledgement");
must(a.M.observe("party_B",b.M.localReady()) && b.M.observe("party_A",a.M.localReady()),"peer acceptance");
a.Site.getTroops <- function(){return [stock.NomadOutlaw,stock.NomadOutlaw];};
wire=o.hostOffer(a.M,cat);
must(bm.M.generateNomad(b.M,cat,"party_B",wire)==null && bm.C.len()==0,"no map on wrong sender");
local left=am.M.generateNomad(a.M,cat,"party_A",wire), right=bm.M.generateNomad(b.M,cat,"party_A",wire);
must(left!=null && right!=null && am.C.len()==5 && bm.C.len()==5,"map construction completed on both mock engines");
must(am.Size.W==32 && bm.Size.H==32 && left.TerrainDigest==right.TerrainDigest &&
    left.CampObstacles>0 && left.CampObstacles==right.CampObstacles,"same dimensions, obstacles and checksum");
foreach(i,c in am.C) must(c==bm.C[i],"same seed and generator call order");
foreach(i,spot in left.Places)
    must(spot.Tile==right.Places[i].Tile && spot.X!=21,"same unblocked defender tiles");
must(left.Places.len()==2 && left.Places[0].Tile!=left.Places[1].Tile,"no duplicate placements");
must(bm.M.spawnNomadDefenders(b.M,cat,"party_B",wire,right)==null,"wrong sender cannot spawn defenders");
local la=am.M.spawnNomadDefenders(a.M,cat,"party_A",wire,left), rb=bm.M.spawnNomadDefenders(b.M,cat,"party_A",wire,right);
must(la!=null && rb!=null && la.len()==2 && rb.len()==2,"defender placement at both role scenes");
foreach(i,d in la)
    must(d.Actor.Faction==975 && rb[i].Actor.Faction==476 && d.Actor.Armed && rb[i].Actor.Armed &&
        d.Actor.getTile().ID==rb[i].Actor.getTile().ID,"equipment, faction, tiles for both roles");
foreach(i,c in am.C) must(c==bm.C[i],"deterministic defender seeds");
print("BB_COOP_NOMAD_MAP_DRIVER=PASS\n");
