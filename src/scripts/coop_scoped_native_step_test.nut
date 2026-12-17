dofile("src/scripts/coop_scoped_native_step.nut");
function must(v,s){if(!v)throw s;}
function tile(x,z,standing)
{
    return {X=x, Properties={Effect=null},
        function hasZoneOfControlOtherThan(_){return z>0;},
        function getZoneOfControlCountOtherThan(_){return z;},
        function getDistanceTo(o){return standing==null?abs(this.X-o.X):standing;}
    };
}
local under=tile(0,1,null), outside=tile(1,0,null), near=tile(1,1,null);
local mover={Immune=false,function getID(){return 11;},function getAlliedFactions(){return [1];},
    function getCurrentProperties(){return {IsImmuneToZoneOfControl=this.Immune};}};
local native={function onAttackOfOpportunity(a,enter){must(this.getID()==12 && a==mover && !enter,"native receiver and target");++this.NativeCalls;return true;}};
local foe={NativeCalls=0,OnEntry=false,function getID(){return 12;},function isAlive(){return true;},function isPlacedOnMap(){return true;},
    function getTile(){return tile(2,0,1);},function onMovementInZoneOfControl(_,enter){return !enter || this.OnEntry;},
    function getSkills(){return {function getAttackOfOpportunity(){return {function getID(){return "actives.thrust";}};}};}};
foe.setdelegate(native);
foe.coopHasDepartureWitness <- function(){return true;};
foe.onAttackOfOpportunity <- function(target,enter){
    local root=this.getroottable(), mark="CoopScopedDepartureWitness" in root?root.CoopScopedDepartureWitness:null;
    if(mark!=null)mark(this,target,enter,false);
    local hit=native.onAttackOfOpportunity.call(this,target,enter);
    if(mark!=null)mark(this,target,enter,true,hit);
    return hit;
};
local q={Actor=mover,Owner="party_A",Nonce=1,Enemies=[{Actor=foe,Slot=2}]};
local src=clone coop_scoped_native_step;
src.m=clone src.m;
local check=src.reaction(q,under,outside);
must(check && check.Skill=="actives.thrust","ordinary combat actor with spear");
must(src.reaction(q,under,near)!=false,"same opponent also controls destination");
foe.OnEntry=true;
must(src.reaction(q,under,near)==false,"do not ignore an additional entry reaction");
foe.OnEntry=false;
mover.Immune=true;
must(src.reaction(q,under,outside)==null,"immunity avoids attacking, not movement");
mover.Immune=false;
under.Properties.Effect={Type="smoke"};
must(src.reaction(q,under,outside)==null,"exit through smoke uses ordinary movement");
under.Properties.Effect=null;
must(src.reaction(q,tile(0,2,null),outside)==false,"multiple attackers still not supported");
src.plan=function(_q,_t,_c){return {Wire="native-step-test",Foe=check};};
local seeds=[], tick={function getRealTimeF(){return 1.0;}};
must(src.begin(q,"native-step-test",null,null,tick,function(s){seeds.push(s);}),"arm native callback");
must(("CoopScopedDepartureWitness" in getroottable()) && foe.onAttackOfOpportunity(mover,false),"native skill actually invoked");
must(seeds.len()==1 && src.m.Running.Reaction==2 && src.m.Running.Hit && foe.NativeCalls==1,"one observed seeded reaction");
src.stop();
must(!("CoopScopedDepartureWitness" in getroottable()),"restore scope after movement");
must(!src.begin(q,"native-step-test",null,null,tick,function(s){}),"no nonce replay");
print("BB_COOP_ORDINARY_DEPARTURE_REACTION=PASS\n");
