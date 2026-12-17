dofile("src/scripts/coop_scoped_ai_turn.nut");
local c=clone ::coop_scoped_ai_turn;
c.m=clone ::coop_scoped_ai_turn.m;
if (c.recordCycle(null) || c.recordCycle("initial")) throw "AI_NO_PROGRESS_BASELINE";
for(local i=0;i<3;++i) if(c.recordCycle("initial")) throw "AI_NO_PROGRESS_PREMATURE";
if (c.recordCycle("actor-moved")) throw "AI_NO_PROGRESS_MOTION_NOT_RESET";
for(local i=0;i<3;++i) if(c.recordCycle("actor-moved")) throw "AI_NO_PROGRESS_PREMATURE_AFTER_MOVE";
if (!c.recordCycle("actor-moved")) throw "AI_NO_PROGRESS_NO_BOUNDED_FALLBACK";
if (c.recordCycle("armor-was-damaged")) throw "AI_NO_PROGRESS_DAMAGE_NOT_RESET";
local live={isAlive=function(){return true;},isPlacedOnMap=function(){return true;},
    isPlayerControlled=function(){return false;},getID=function(){return 99;}};
local corpse={isAlive=function(){return false;},isPlacedOnMap=function(){return false;},
    getID=function(){return 0;}};
if(c.findEnemy(live,[{Slot=1,Actor=corpse},{Slot=2,Actor=null},{Slot=3,Actor=live}])!=3)
    throw "AI_AUTHORITY_STALE_CORPSE_HANDLE";
if(c.findEnemy(live,[{Slot=1,Actor=live},{Slot=2,Actor=live}])!=null ||
   c.findEnemy(live,[{Slot=1,Actor=corpse},{Slot=1,Actor=live}])!=null)
    throw "AI_AUTHORITY_DUPLICATE_LIVE_ID";
print("LOCATION_AI_EMPTY_CYCLE_POLICY_PASS\n");