// Run the unmodified stock isUsable method against a tiny mocked board.
// This proves the branch rules, not a live multiplayer action.
function inherit(path,body) { return body; }
dofile("../vanilla-1.5.0.15/scripts/skills/actives/spearwall.nut");
function need(v,m){if(!v)throw m;}
local tile={ Zones=[], function hasZoneOfControlOtherThan(allies){
    foreach(f in this.Zones) if(allies.find(f)==null) return true;
    return false;
}};
local props={IsSpecializedInSpears=false};
local a={function getCurrentProperties(){return props;},function getTile(){return tile;},
    function getAlliedFactions(){return [1,2];}};
local container={Effect=false,function getActor(){return a;},
    function hasSkill(id){return id=="effects.spearwall" && this.Effect;}};
local s=clone spearwall;
s.Tactical<-{function isActive(){return true;}};
s.skill<-{function isUsable(){return true;}};
s.getContainer<-function(){return container;};
need(s.isUsable(),"empty flank");
tile.Zones=[2];
need(s.isUsable(),"allied zone does not prohibit spearwall");
tile.Zones=[2,6];
need(!s.isUsable(),"hostile zone prohibits use without mastery");
props.IsSpecializedInSpears=true;
need(s.isUsable(),"native spear mastery permits hostile zone");
container.Effect=true;
need(!s.isUsable(),"active spearwall cannot be reapplied");
print("BB_COOP_STOCK_SPEARWALL_ZOC_MODEL=PASS\n");