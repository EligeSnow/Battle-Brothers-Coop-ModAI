dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_qa_one_battle_button_queue.nut");
function mk(path){local o=clone getroottable()[path.slice(8)];if("m" in o)o.m=clone o.m;o.new<-mk;return o;}
function need(v,m){if(!v)throw m;}
local x=mk("scripts/coop_qa_one_battle_button_queue"),
      a="party_A", b="party_B", first="actives.spearwall", second="actives.shieldwall";
local plan=[{Role=a,Phase=1,ActorSlot=1,Skill=first},{Role=b,Phase=1,ActorSlot=1,Skill=first},
           {Role=a,Phase=2,ActorSlot=1,Skill=second},{Role=b,Phase=2,ActorSlot=1,Skill=second}];
need(x.configure("3",plan,8),"same battle planned for both roles");
need(!x.applied("3",a,1,second,"1","VERIFIED_EFFECT") &&
    !x.applied("4",a,1,first,"1","VERIFIED_EFFECT") &&
    !x.applied("3",a,1,first,"1","REFUSED"),"no wrong beat, battle, or refusal");
need(x.applied("3",a,1,first,"1","VERIFIED_EFFECT") && !x.nextPhase("3"),"must see the other role");
need(x.applied("3",b,1,first,"1","VERIFIED_EFFECT") && x.nextPhase("3"),"both receipts unlock new loadout");
need(!x.applied("3",a,1,second,"1","VERIFIED_EFFECT") &&
    x.applied("3",a,1,second,"2","HIT") && x.applied("3",b,1,second,"2","MISS"),"owner-specific nonce and actual attempts");
need(!x.complete("3") && x.nextPhase("3") && x.complete("3"),"close only the fully witnessed battle");
print("BB_COOP_ONE_BATTLE_BUTTON_QUEUE_MODEL=PASS\n");