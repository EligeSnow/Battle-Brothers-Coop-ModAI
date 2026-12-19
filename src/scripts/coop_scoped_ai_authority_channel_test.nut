dofile("src/scripts/coop_scoped_ai_authority.nut");
dofile("src/scripts/coop_scoped_ai_authority_channel.nut");
function must(v,msg){if(!v)throw msg;}
function port(role){
    local x=clone coop_scoped_ai_authority_channel;x.m=clone x.m;
    x.new<-function(path){local y=clone coop_scoped_ai_authority;y.m=clone y.m;return y;};
    must(x.setup(role,"77","19","4",8),"setup");
    return x;
}
local host=port("party_A"),guest=port("party_B");
local s={packet="UNAVAILABLE",reply="UNAVAILABLE",delivered=false,block=true,polls=0,projections=0,rev=0,
    function coopNativePublishNpcEntityStream(p){++this.rev;this.packet=p;this.delivered=false;return "QUEUED:"+this.rev;},
    function coopNativeNpcEntityStreamAckedRevision(){return this.delivered?this.rev.tostring():"0";},
    function coopNativeTakeGuestTactical(){local x=this.reply;this.reply="UNAVAILABLE";return x;},
    function coopNativeNextNpcEntityStream(){++this.polls;local x=this.packet;this.packet="UNAVAILABLE";this.delivered=true;return x;},
    function coopNativePublishGuestTactical(r){if(this.block)return "REJECT: busy";this.reply=r;return "QUEUED";}
};
local project=function(k,p){++s.projections;return {AP=4,Fat=12,Stamp=217};};
must(host.hostQueue("skill","actives.puncture,hit",4,12,217),"queue");
must(host.hostPoll(s)=="WAIT_DELIVERY","send");
must(guest.guestPoll(s,project)=="WAIT_ACK" && s.projections==1,"project before ack");
must(host.hostPoll(s)=="WAIT_PROJECTION" && !host.canRelease(),"delivery is not gameplay acknowledgement");
s.block=false;
must(guest.guestPoll(s,project)=="APPLIED" && s.projections==1 && s.polls==1,"no duplicate projection on backpressure");
must(host.hostPoll(s)=="CONFIRMED" && !host.canRelease(),"action confirmed, not turn end");
must(host.hostQueue("finish","turn",4,12,217) && host.hostPoll(s)=="WAIT_DELIVERY","queue turn finish");
must(guest.guestPoll(s,project)=="APPLIED" && !guest.pollRelease(s) &&
    host.hostPoll(s)=="CONFIRMED" && !host.pollRelease(s) && !host.canRelease(),
    "guest waits for host release; host waits for delivery");
must(guest.pollRelease(s) && host.pollRelease(s) && guest.canRelease() && host.canRelease(),
    "both release after the explicit barrier");
local badHost=port("party_A"),badGuest=port("party_B");
must(badHost.hostQueue("skill","actives.stab,miss",4,12,218) && badHost.hostPoll(s)=="WAIT_DELIVERY","queue mismatch");
local caught=false;
try{badGuest.guestPoll(s,project);}catch(e){caught=e=="scoped-ai-projection-PROJECTION_FAILED";}
must(caught && s.reply=="UNAVAILABLE" && !badGuest.canRelease() && !badHost.canRelease(),"mismatch cannot be acknowledged");
local mover=port("party_A"), replica=port("party_B"), begins=0, ticks=0;
local beginMove=function(k,p)
{
    if(k!="move"||p!="4,5>4,6")throw "wrong native command";
    ++begins;
    return {Poll=function(){++ticks;return ticks<2?null:{AP=2,Fat=14,Stamp=562};}};
};
must(mover.hostQueue("move","4,5>4,6",2,14,562)&&mover.hostPoll(s)=="WAIT_DELIVERY","queue native move");
must(replica.guestPoll(s,beginMove)=="WAIT_NATIVE"&&mover.hostPoll(s)=="WAIT_PROJECTION","no move ack on start");
must(replica.guestPoll(s,beginMove)=="WAIT_NATIVE"&&mover.hostPoll(s)=="WAIT_PROJECTION","no move ack during animation");
must(replica.guestPoll(s,beginMove)=="APPLIED"&&mover.hostPoll(s)=="CONFIRMED"&&begins==1&&ticks==2,
    "native move acknowledged exactly once after arrival");
print("BB_COOP_HOST_AI_NATIVE_CHANNEL_MODEL=PASS\n");