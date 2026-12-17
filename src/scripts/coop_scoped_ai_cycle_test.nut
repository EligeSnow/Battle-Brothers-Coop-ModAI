dofile("coop_scoped_ai_turn.nut");
local ai=clone coop_scoped_ai_turn; ai.m=clone ai.m;
function check(v,w){if(!v) throw w;}
check(!ai.evaluationCycle(true,-3,true,-2),"startup is not completion");
check(!ai.evaluationCycle(true,-2,true,-1),"strategy is not completion");
check(ai.evaluationCycle(true,-1,true,-3),"stock fast path completes in one call");
check(ai.evaluationCycle(true,17,true,-3),"stock slow path completes");
check(ai.evaluationCycle(false,-3,true,-3),"execution returns to evaluation");
check(!ai.evaluationCycle(true,-3,true,-3),"parked evaluator not a cycle");
check(!ai.evaluationCycle(true,-1,false,-3),"pending execution not a cycle");
check(!ai.recordCycle("state1"),"initial");
for(local i=0;i<3;++i) check(!ai.recordCycle("state1"),"not yet exhausted");
check(!ai.recordCycle("state2"),"changed board resets");
for(local i=0;i<3;++i) check(!ai.recordCycle("state2"),"repeat still bounded");
check(ai.recordCycle("state2"),"four identical complete cycles");
print("BB_COOP_RAID_AI_CYCLE_POLICY=PASS\n");
