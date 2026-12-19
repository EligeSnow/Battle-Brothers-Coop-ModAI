dofile("src/scripts/coop_scoped_ai_authority.nut");
function must(v,msg){if(!v)throw msg;}
function make(role,epoch="9"){
    local o=clone coop_scoped_ai_authority;o.m=clone o.m;
    must(o.setup(role,"s42","battle7",epoch,3),"setup");
    return o;
}
local host=make("party_A"), guest=make("party_B"), stale=make("party_A","8");
local b={HP=63,Armor=18,Events=[],GuestDecisions=0};
local apply=function(k,p){
    if(k=="move" && p!="13,7>14,7")return false;
    if(k=="skill"){
        if(p!="actives.puncture,party_B,2,hit,38,18")return false;
        b.HP=38;b.Armor=18;
    }
    if(k=="finish" && p!="38,18")return false;
    b.Events.push(k);
    return true;
};
local move=host.hostRecord("move","13,7>14,7");
must(move!=null && host.hostRecord("skill","early")==null,"one outstanding host event");
must(guest.hostRecord("skill","not-authorized")==null,"guest cannot originate turn");
must(guest.guestApply(stale.hostRecord("move","13,7>14,7"),apply)=="REJECT","wrong turn");
must(guest.guestApply("AIA1;s42;battle7;9;3;2;move;13,7>14,7",apply)=="REJECT","reordered record");
must(guest.guestApply(move,apply)=="APPLIED" && guest.guestApply(move,apply)=="DUPLICATE","movement exactly once");
must(!host.hostAck(move+"x") && host.hostAck(move),"ack binds exact projected event");
local hit=host.hostRecord("skill","actives.puncture,party_B,2,hit,38,18");
must(guest.guestApply(hit,apply)=="APPLIED" && host.hostAck(hit),"host's exact action and result");
must(guest.guestApply(move,apply)=="REJECT" && !guest.canRelease(),"old action and early release");
local done=host.hostRecord("finish","38,18");
must(!host.canRelease() && guest.guestApply(done,apply)=="APPLIED" && guest.canRelease(),"guest projects finish");
must(host.hostAck(done) && host.canRelease() && b.HP==38 && b.Armor==18 &&
    b.Events.len()==3 && b.GuestDecisions==0,"identical result and no guest decision");
local bad=make("party_B"), calls=0;
local fail=function(k,p){++calls;return false;};
must(bad.guestApply(move,fail)=="PROJECTION_FAILED"&&bad.guestApply(move,fail)=="REJECT"&&calls==1&&!bad.canRelease(),"partial failure cannot replay");
print("BB_COOP_HOST_AI_ORDERED_JOURNAL_MODEL=PASS\n");