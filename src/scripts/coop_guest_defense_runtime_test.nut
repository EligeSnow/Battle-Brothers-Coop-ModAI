dofile("src/scripts/coop_encounter_snapshot.nut");
dofile("src/scripts/coop_guest_defense_runtime.nut");
local rx={Doc=null,Clock=0.0,Attempts=0};
local marker={}, npc={};
local model={
    function timing(t){return (typeof t=="integer" || typeof t=="float") && t>=0;},
    function accept(rt,sync,text,now){rx.Doc=text;return text=="GD1;test";},
    function guestDocument(rt,sync,own,assets,player,pulse){return own==null?null:"GD1;test"+pulse;},
    function current(rt,sync,paused,now){return paused || rx.Doc==null?null:{Seed="13",Seq="30",Marker=marker,X=1,Y=2};}
};
function make(p){
    if(p=="scripts/coop_guest_defense_projection")return clone model;
    local t=clone getroottable()[p.slice(8)];
    if("m" in t)t.m=clone t.m;
    t.new<-make;
    return t;
}
function need(x,s){if(!x)throw s;}
function rt(role){
    return {Role=role, Link="LIVE", Phase="WORLD", Pending="UNAVAILABLE",
        function coopNativeLocalPartyId(){return this.Role;},function coopNativeSessionSeed(){return "13";},
        function coopNativePeerLink(){return this.Link;},function coopNativeWorldPhase(){return this.Phase;},
        function coopNativeArmApplicationLane(x){return x=="BB-COOP-APPLICATION-LANE-1"?"READY":"NO";},
        function coopNativeTakeApplication(x){if(x!="d")throw x;local t=this.Pending;this.Pending="UNAVAILABLE";return t;},
        function coopNativePublishApplication(w){++rx.Attempts;return w.find("d|GD1;test")==0?"QUEUED:1":"REJECT";}
    };
}
local a=make("scripts/coop_guest_defense_runtime"), b=make("scripts/coop_guest_defense_runtime"), ra=rt("party_A"), rb=rt("party_B");
need(a.configure(ra) && b.configure(rb),"both controllers configure independently");
need(!b.bindAI(function(){return rx.Clock;}),"guest cannot bind host scorer");
need(b.tick({}, {},null,null,false,1) && b.tick({}, {},null,null,false,1.3) && rx.Attempts==1,"throttle early refresh");
need(b.tick({}, {},null,null,false,2) && rx.Attempts==2 && b.m.Pulse==2,"stationary guest refreshes on its own sequence");
need(a.bindAI(function(){return rx.Clock;}) && !a.bindAI(function(){return rx.Clock;}),"exactly one host binding");
need(ra.CoopGuestDefenseProjection()==null,"no projection without an accepted payload");
ra.Pending="GD1;test";rx.Clock=2.0;
need(a.tick({},null,null,null,false,2.0) && ra.CoopGuestDefenseProjection()!=null,"host consumes its own inbox");
local proof={Role="party_B",Seed="13",Seq="30",Marker=marker,GuestX=1,GuestY=2,Enemy=npc};
need(ra.CoopGuestDefenseContact(proof) && !ra.CoopGuestDefenseContact(proof),"cannot report contact twice in one buffer");
need(a.take(2.1)==proof && a.take(2.1)==null,"authoritative reservation gets one contact");
rx.Clock=3.0;need(ra.CoopGuestDefenseProjection()==null,"world-frame freshness checked at scoring");
need(a.tick({},null,null,null,true,3.0) && ra.CoopGuestDefenseProjection()==null,"pause hides candidate");
ra.Link="LOST";need(!a.tick({},null,null,null,false,3.1) && a.take(3.1)==null,"lost connection discards pending authorization");
print("BB_COOP_GUEST_DEFENSE_RUNTIME=PASS\n");
