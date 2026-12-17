dofile("src/scripts/coop_shared_bandit_rendezvous_qa.nut");
local r=clone coop_shared_bandit_rendezvous_qa; r.m=clone r.m;
r.new <- function(_n) {return {pieces=function(s,ch) {
    local parts=[],tail=0;
    for(local i=0;i<s.len();++i) if(s[i]==ch){parts.push(s.slice(tail,i));tail=i+1;}
    parts.push(s.slice(tail));return parts;
}};};
function check(v,m){if(!v) throw m;}
local k1="contract.drive_away_bandits,14,22,R,37,44";
local k2="contract.drive_away_bandits,14,22,R,47,44";
local k3="contract.drive_away_bandits,14,22,R,48,44";
local k4="contract.drive_away_bandits,77,22,R,48,44";
local wire=r.listText("93",[k1,k2]);
check(wire!=null && r.readKeys("93",wire).len()==2 && r.readKeys("94",wire)==null,"same session");
check(r.listText("93",[k2,k1])==null && r.listText("93",[k1,k1])==null &&
    r.listText("93",[k1+";second"])==null,"strict list");
local map={}; map[k1]<-{Name="local-only"};map[k3]<-{Name="matching"};
r.m.Local={Keys=[k1,k3],ByKey=map};
check(r.pick([k2,k3]).Name=="matching" && r.pick([k2,k4])==null,"only common natural offer");
print("BB_COOP_SHARED_BANDIT_RENDEZVOUS_QA=PASS\n");
