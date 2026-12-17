function must(v,m){if(!v)throw m;}
dofile("src/scripts/coop_arena_admission_gate.nut");
dofile("src/scripts/coop_arena_live_consent.nut");
local baseGate=coop_arena_admission_gate,proto=coop_arena_live_consent;
local now=100.0, ctx=[], pipe=[], ownerOnGuest=0, fresh={};
local function reset()
{
    ctx=[{Town="17",OwnID="19",Live=true,Owned=true},{Town="17",OwnID="88",Live=true,Owned=true}];
    pipe=[{Inbox=[],Counter=10,Ack="10",Owed=null,Back=0,Sends=0, Takes=0},
          {Inbox=[],Counter=50,Ack="50",Owed=null,Back=0,Sends=0,Takes=0}];
}
reset();
local function make(i)
{
    local me=pipe[i], them=pipe[1-i], state=ctx[i], role=i==0?"party_A":"party_B";
    local w=clone proto;w.m=clone w.m;
    must(w.configure({
        Role=role,Seed="5",Town="17",
        GateFactory=function(){local x=clone baseGate;x.m=clone x.m;return x;},
        CurrentTown=function(){return state.Town;},
        SessionLive=function(r,seed){return r==role && seed=="5" && state.Live;},
        Now=function(){return now;},
        OwnContract=function(t,id){
            if(i!=0) {++ownerOnGuest;return false;}
            return t==state.Town && id==state.OwnID && state.Owned;
        },
        LocalSlots=function(slots){return slots.len()>0 && slots[0]<=8;},
        GuestProof=function(slots){return i==0 && slots.len()>0 && slots[0]!=8;},
        AllowIncoming=function(t,h,nonce){return i==1 && t==state.Town && h=="19" && h!=state.OwnID;},
        Fresh=function(s,r){
            local k=r+";"+s.Seed+";"+s.Town+";"+s.HostContract+";"+s.Nonce;
            if(k in fresh)return false;
            fresh[k] <- true; return true;
        },
        Publish=function(s){
            if(me.Back>0){--me.Back;return "BUSY";}
            must(me.Owed==null,"one outstanding");
            ++me.Sends;me.Owed=""+(++me.Counter);
            them.Inbox.push({Role=role,Body=s});
            return "QUEUED:"+me.Owed;
        },
        Ack=function(){return me.Ack;},
        Take=function(){++me.Takes;return me.Inbox.len()==0 ? null : me.Inbox.remove(0);}
    }),"configure");
    return w;
}
local function ack(i){local p=pipe[i];if(p.Owed!=null){p.Ack=p.Owed;p.Owed=null;}}
local a=make(0),b=make(1);
pipe[0].Back=2;pipe[1].Back=1;
must(!b.hostStart("19","11",[1]) && a.hostStart("19","11",[2,3]) &&
     a.takeHostConsent()==null && b.guestInvite()==null,"host explicit start only, no permit");
must(a.tick()=="INVITING" && a.tick()=="INVITING" && pipe[0].Sends==0 && pipe[1].Inbox.len()==0,
     "retry on non-accepting backpressure, no spurious sends");
must(a.tick()=="INVITING" && b.tick()=="INVITED","authenticated guest inbox");
local invite=b.guestInvite();
must(invite!=null && invite.Scope.HostContract=="19" && ctx[1].OwnID=="88" &&
     ownerOnGuest==0,"host contract has no relationship to guest contract id");
must(!b.guestVote(invite.Offer,true,[1]) && !b.guestPresented("invalid") &&
     b.guestPresented(invite.Offer) && pipe[1].Sends==0 && a.takeHostConsent()==null,
     "native presentation separate from vote");
must(!b.guestVote(invite.Offer,true,[1,2]) && b.guestVote(invite.Offer,true,[1]),
    "exact explicit approval of legal roster");
must(b.tick()=="VOTING" && pipe[1].Sends==0 && b.tick()=="VOTING" && pipe[1].Sends==1,
    "vote is retained through backpressure");
must(a.tick()=="INVITING" && a.takeHostConsent()==null && pipe[0].Takes==0,
    "host holds guest vote without removing it before invitation ACK");
ack(0);must(a.tick()=="READY" && a.tick()=="READY" && pipe[0].Takes==1 && b.takeHostConsent()==null,
    "only host may consume authenticated decision");
local consent=a.takeHostConsent();
must(consent!=null && consent.Contract=="19" && consent.Nonce=="11" && consent.Guest[0]==1 &&
    a.takeHostConsent()==null,"one-shot exact evidence, no native call required");
ack(1);must(b.tick()=="ACCEPTED" && b.takeHostConsent()==null && ownerOnGuest==0,"guest waits for own ACK");
reset();a=make(0);b=make(1);
must(a.hostStart("19","12",[1]) && a.tick()=="INVITING" && b.tick()=="INVITED","decline setup");
invite=b.guestInvite();must(b.guestPresented(invite.Offer) && b.guestVote(invite.Offer,false,[]),"explicit decline");
b.tick();ack(0);ack(1);
must(a.tick()=="DECLINED" && b.tick()=="DECLINED" && a.takeHostConsent()==null,"decline never grants");
reset();a=make(0);b=make(1);
must(a.hostStart("19","13",[1]) && a.tick()=="INVITING","wrong town setup");
ctx[1].Town="25";
must(b.tick()=="FROZEN" && b.guestInvite()==null && pipe[1].Takes==0,"exact actual guest town prevents UI");
reset();a=make(0);b=make(1);
must(a.hostStart("19","14",[1]) && a.tick()=="INVITING" && b.tick()=="INVITED","late setup");
invite=b.guestInvite();now+=31.0;
must(b.guestInvite()==null && !b.guestPresented(invite.Offer) && b.tick()=="FROZEN" &&
    a.tick()=="FROZEN" && a.takeHostConsent()==null,"offer expiration before decision");
reset();a=make(0);b=make(1);
must(a.hostStart("19","15",[1]) && a.tick()=="INVITING" && b.tick()=="INVITED","live-loss setup");
invite=b.guestInvite();must(b.guestPresented(invite.Offer) && b.guestVote(invite.Offer,true,[1]),"vote");
b.tick();ack(0);must(a.tick()=="READY","host has matched proof");
ctx[0].Live=false;
must(a.takeHostConsent()==null && a.tick()=="FROZEN","session loss after authenticated vote");
reset();b=make(1);
pipe[1].Inbox.push({Role="party_B",Body="ARO1;seed=5;town=17;contract=19;offer=25;host=1"});
must(b.tick()=="FROZEN" && b.guestInvite()==null,"forged sender doesn't present");
reset();b=make(1);
pipe[1].Inbox.push({Role="party_A",Body="ARO1;seed=5;town=17;contract=19;offer=11;host=2,3"});
must(b.tick()=="FROZEN" && b.guestInvite()==null,"fresh service prevents old board replay across controller");
reset();a=make(0);
must(a.hostStart("19","16",[1]) && a.tick()=="INVITING","ahead ACK setup");
pipe[0].Ack="12";
must(a.tick()=="FROZEN" && a.takeHostConsent()==null,"unexpected ACK revision fails closed");
print("BB_STANDARD_ARENA_LIVE_CONSENT=PASS host_start guest_actual_town opaque_host_contract shown_then_vote backpressure exact_ack decline timeout replay no_native_launch\n");
