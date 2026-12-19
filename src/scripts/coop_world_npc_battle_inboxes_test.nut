foreach(n in ["coop_encounter_snapshot","coop_world_encounter_inbox","coop_world_plan_inbox"])
    dofile("src/scripts/"+n+".nut");
function mk(path){local o=clone getroottable()[path.slice(8)];if("m" in o)o.m=clone o.m;o.new<-mk;return o;}
function need(v,m){if(!v)throw m;}
local r={Role="party_A",In=[],Asks=0,
    function coopNativeLocalPartyId(){return this.Role;},function coopNativeSessionSeed(){return "13";},
    function coopNativePeerLink(){return "LIVE";},function coopNativeWorldPhase(){return "WORLD";},
    function coopNativeTakeGuestWorldEncounter(){++this.Asks;return this.In.len()==0?"UNAVAILABLE":this.In.remove(0);},
    function coopNativeNextNpcEntityStream(){return this.coopNativeTakeGuestWorldEncounter();},
    function coopNativeEncounterSnapshot(){return "E1;seq=1;A=0,0,0,0,A;B=0,0,0,0,A";}};
local a=mk("scripts/coop_world_encounter_inbox"), neutral={function owns(w){return w=="N";}},
    out=[];
need(a.configure(r,neutral,function(w,t){out.push("N:"+w);},true),"host existing owner");
need(a.registerNpcEngagement(r,function(w){return w=="B" || w=="N";},
    function(w,t){out.push("B:"+w);}),"route verified NPC picks through same reader");
r.In=["N","B","L"];
a.pumpNeutral(r,1);a.pumpNeutral(r,2);a.pumpNeutral(r,3);
need(out.len()==2 && out[0]=="N:N" && out[1]=="B:B" && r.Asks==3,"neutral precedence and no overlapping readers");
need(a.takeLocation(r,4,true)=="L" && r.Asks==3,"ordinary location remains queued");
r.Role="party_B";
local b=mk("scripts/coop_world_plan_inbox"), offer="NPSB1;rev=0;NPC_ENGAGEMENT1;seed=13;nonce=2";
need(b.configure(r,true),"guest existing owner");
r.In=[offer];
need(b.take(r,"LOCATION_PLAN1",6)=="UNAVAILABLE" &&
    b.take(r,"NEUTRAL_PLAN1",6)=="UNAVAILABLE" && b.take(r,"NPC_ENGAGEMENT1",6)==offer,"route exact guest plan once");
print("BB_COOP_NPC_BATTLE_SHARED_INBOXES=PASS\n");
