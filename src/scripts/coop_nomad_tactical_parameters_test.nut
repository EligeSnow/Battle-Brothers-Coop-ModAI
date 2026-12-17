dofile("src/scripts/coop_nomad_live_match_test.nut");
dofile("src/scripts/coop_hostile_troop_manifest.nut");
dofile("src/scripts/coop_nomad_defender_offer.nut");
dofile("src/scripts/coop_nomad_tactical_parameters.nut");
dofile("src/scripts/coop_encounter_snapshot.nut");
local manifest=clone coop_hostile_troop_manifest;
manifest.new <- function(_path) { return coop_encounter_snapshot; };
local map=clone coop_nomad_tactical_parameters;
local offer=clone coop_nomad_defender_offer;
offer.new <- function(_path) { return manifest; };
map.new <- function(_path) { return offer; };
map.Const <- {Tactical={LocationTemplate={Template=[],Fortification=0,OwnedByFaction=0,ShiftX=0,ShiftY=0,CutDownTrees=true,ForceLineBattle=false,AdditionalRadius=0}}};
local stock={NomadOutlaw={ID=44,Variant=0,Row=0,Script=manifest.NomadPaths.NomadOutlaw}};
local catalog=manifest.localCatalog(stock,true);
local wire=null;
local h=make("party_A",975), g=make("party_B",476);
must(open(h) && open(g) && map.prepare(h.M,catalog,"party_A",wire)==null,"no scene before mutual readiness");
must(h.M.observe("party_B",g.M.localReady()) && g.M.observe("party_A",h.M.localReady()),"same ordinary objective");
h.Site.getTroops <- function(){return [stock.NomadOutlaw];};
wire=offer.hostOffer(h.M,catalog);
local a=map.prepare(h.M,catalog,"party_A",wire), b=map.prepare(g.M,catalog,"party_A",wire);
must(a!=null && b!=null && a.Seed==b.Seed && a.X==b.X && a.Y==b.Y,"canonical seed and coords");
must(a.Locale.OwnedByFaction==975 && b.Locale.OwnedByFaction==476,"resolve native faction locally");
must(a.TerrainTemplate=="tactical.desert" && a.Locale.Template[0]=="tactical.desert_camp" &&
    a.Locale.Template[1]==null && a.Locale.ShiftX==6 && a.Locale.ShiftY==0 &&
    !a.Locale.CutDownTrees && !a.Locale.ForceLineBattle && a.Locale.Fortification==0 &&
    a.Troops[0].Script==b.Troops[0].Script && a.Troops[0].Type==44,"stock desert params and troop");
must(map.Const.Tactical.LocationTemplate.ShiftX==0 && map.Const.Tactical.LocationTemplate.CutDownTrees,"no mutation");
must(map.prepare(g.M,catalog,"party_A",manifest.captureRows("8",[stock.NomadOutlaw],catalog))==null,"no stale offer");
g.Scene.ShiftX=7;
must(map.prepare(g.M,catalog,"party_A",wire)==null,"no battle when native scene changes");
print("BB_COOP_NOMAD_TACTICAL_PARAMETERS=PASS\n");
