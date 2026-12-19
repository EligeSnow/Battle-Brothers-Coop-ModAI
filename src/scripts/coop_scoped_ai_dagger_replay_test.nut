dofile("src/scripts/coop_scoped_ai_dagger_replay.nut");
local w=coop_scoped_ai_dagger_replay;
function must(v,s){if(!v)throw s;}
local host={draws=0,function rand(a,b){++this.draws;return a;}};
local guest={draws=0,function rand(a,b){++this.draws;return b;}};
local old=guest.rand;
local hp=80,h=20;
local strike=function(math,damage){if(math.rand(1,100)>65)return false;damage(math.rand(8,12));return true;};
local event=w.run(host,@() strike(host,@(d) hp-=d));
local wire=w.envelope("actives.puncture","party_B",2,"80:20","72:20",event.Tape,event.Result);
local data=w.decode(wire);
local rp=w.run(guest,@() strike(guest,@(d) h+=d),data.Tape);
must(data.Skill=="actives.puncture"&&data.Owner=="party_B"&&data.Slot==2,"host selection");
must(rp.Result&&hp==72&&h==28&&guest.draws==0&&guest.rand==old,"same hit and no guest draw");
local miss=w.run(guest,@() strike(guest,@(d) h+=d));
must(!miss.Result&&miss.Tape.len()==1,"stock miss preserved");
local dataMiss=w.decode(w.envelope("actives.stab","party_A",1,"80:20","80:20",miss.Tape,miss.Result));
must(!w.run(host,@() strike(host,@(d) hp-=d),dataMiss.Tape).Result&&hp==72&&host.draws==2,"authoritative miss despite host RNG");
local caught=false;
try { w.run(guest,@() guest.rand(1,99),data.Tape); } catch(e) { caught=e=="dagger-rng-different-range"; }
must(caught&&guest.rand==old,"restore after divergent path");
must(w.decode("actives.stab,party_A,1,80:20,72:20,1,1:100:101")==null,"reject impossible draw");
must(w.decode("actives.stab,party_A,01,80:20,72:20,1,1:100:1")==null,"reject noncanonical slot");
local many=function(math){
    local sum=0;
    for(local i=0;i<180;++i)sum+=math.rand(1,100);
    return sum;
};
local large=w.run(host,@() many(host));
local largeWire=w.envelope("actives.puncture","party_B",2,"80:20","72:20",large.Tape,true);
must(largeWire!=null&&w.run(guest,@() many(guest),w.decode(largeWire).Tape).Result==large.Result,
    "long native callback stays within the stream cap and matches");
local makeDirty=compilestring("return {function setDirty(math){for(local i=0;i<300;++i) math.rand();}}","scripts/entity/tactical/actor.nut");
local cosmetic=makeDirty();
local visualHost={UI=0,Combat=0,function rand(a=null,b=null){if(a==null){++this.UI;return 5;}
    ++this.Combat;return a;}};
local visualGuest={UI=0,Combat=0,function rand(a=null,b=null){if(a==null){++this.UI;return 500;}
    ++this.Combat;return b;}};
local action=function(math){local decision=math.rand(1,100);cosmetic.setDirty(math);return decision;};
local one=w.run(visualHost,@() action(visualHost));
must(one.Tape.len()==1&&visualHost.UI==300&&visualHost.Combat==1,"only the actual combat roll is journaled");
must(w.run(visualGuest,@() action(visualGuest),one.Tape).Result==one.Result&&visualGuest.UI==300&&visualGuest.Combat==0,
    "guest retains local UI IDs without rolling combat");
print("BB_COOP_HOST_AI_DAGGER_TAPE_MODEL=PASS\n");