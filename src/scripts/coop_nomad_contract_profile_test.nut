dofile("src/scripts/coop_nomad_contract_profile.nut");
local p=clone coop_nomad_contract_profile;
local terrain=array(25,""); terrain[22]="tactical.desert";
p.Const <- {World={TerrainTacticalType={Desert=22},TerrainTacticalTemplate=terrain},
    Tactical={FortificationType={None=0}},FactionType={OrientalBandits=14}};
local faction={ID=201,function getID(){return this.ID;}};
local layout={Template=["tactical.desert_camp",null],Fortification=0,CutDownTrees=false,
    ForceLineBattle=false,ShiftX=6,ShiftY=0,AdditionalRadius=0,OwnedByFaction=0};
local tile={TacticalType=22,Coords={X=21,Y=-19}}, htile={Coords={X=19,Y=-3}};
local flags={Set={},function get(k){return k in this.Set?this.Set[k]:false;}};
local home={function getTile(){return htile;},function isEnterable(){return true;}};
local site={m={OnDestroyed=null},Variant="location.nomad_tents",Faction=201,Alive=true,
    function isAlive(){return this.Alive;},
    function isLocation(){return true;},function getTypeID(){return this.Variant;},
    function isEnterable(){return false;},function isAttackable(){return true;},
    function isDestructible(){return true;},function isAlliedWithPlayer(){return false;},
    function getFaction(){return this.Faction;},function getFlags(){return flags;},
    function getTile(){return tile;},function getCombatLocation(){return layout;}
};
function weak(t){return {function isNull(){return false;},function get(){return t;}};}
local c={m={Flags=flags,Destination=weak(site)},Kind="contract.drive_away_nomads",Phase="Running",
    function getType(){return this.Kind;},function getActiveState(){return {ID=this.Phase};},
    function getHome(){return weak(home);}
};
local world={Contracts={Active=c,function getActiveContract(){return this.Active;}},
    FactionManager={function getFactionOfType(t){return t==14?faction:null;}}};
function need(ok,msg){if(!ok) throw msg;}
function reject(msg){need(p.probe(world,c)==null,msg);}
local r=p.probe(world,c);
need(r!=null && r.Site==site && r.Scene.FactionID==201 && r.Scene.Template=="tactical.desert_camp" &&
    r.Scene.TerrainTemplate=="tactical.desert" && !r.Scene.CutDownTrees &&
    r.Objective.Type=="contract.drive_away_nomads" && r.Objective.Kind=="location.nomad_tents" &&
    r.Objective.HX==19 && r.Objective.HY==-3 && r.Objective.TX==21 && r.Objective.TY==-19,"ordinary profile");
faction.ID=580; site.Faction=580;
local other=p.probe(world,c);
need(other!=null && other.Objective.TX==r.Objective.TX && other.Scene.FactionID!=r.Scene.FactionID &&
    !("FactionID" in other.Objective),"world-local owner not part of wire identity");
foreach (flag in p.VariantFlags)
{
    flags.Set[flag] <- true; reject(flag); delete flags.Set[flag];
}
c.Phase="Offer"; reject("branch cannot be proven before acceptance"); c.Phase="Running";
c.Kind="contract.drive_away_bandits"; reject("other type"); c.Kind="contract.drive_away_nomads";
world.Contracts.Active=clone c; reject("different active instance"); world.Contracts.Active=c;
site.Variant="location.nomad_tent_city"; reject("different location"); site.Variant="location.nomad_tents";
tile.TacticalType=23; reject("desert hills"); tile.TacticalType=24; reject("oasis"); tile.TacticalType=22;
site.Faction=201; reject("different faction"); site.Faction=580;
layout.CutDownTrees=true; reject("nonstock scene"); layout.CutDownTrees=false;
layout.Template[0]="tactical.human_camp"; reject("wrong tactical template"); layout.Template[0]="tactical.desert_camp";
flags.Set.IsEventLocation <- true; reject("event location"); delete flags.Set.IsEventLocation;
site.m.OnDestroyed=function(d){}; reject("scripted callback"); site.m.OnDestroyed=null;
tile.Coords.Y=9999999; reject("unbounded coords"); tile.Coords.Y=-19;
c.m.Destination=null; reject("no target");
need(layout.OwnedByFaction==0,"read-only profile");
print("BB_COOP_NOMAD_CONTRACT_PROFILE_PASS\n");
