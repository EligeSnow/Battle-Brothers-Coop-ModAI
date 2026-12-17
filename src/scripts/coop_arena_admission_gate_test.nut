function must(v,m){if(!v)throw m;}
dofile("src/scripts/coop_arena_admission_gate.nut");
local proto=coop_arena_admission_gate, now=100.0,
      live=true,owner=true,collars=true,remoteCollars=true;
local function make(_role,_contract="19")
{
    local g=clone proto;g.m=clone g.m;
    must(g.configure({
        Role=_role,Seed="5",Town="17",Contract=_contract,
        Now=function(){return now;},Live=function(){return live;},
        Owner=function(t,c){return owner && t=="17" && c==_contract;},
        LocalSlots=function(slots){return collars;},
        GuestProof=function(slots){return remoteCollars;}
    }),"gate setup");
    return g;
}
local host=make("party_A"), guest=make("party_B");
must(guest.invite("1",[1])==null && host.vote(true,[2])==null &&
     host.takeHostConsent()==null && guest.takeHostConsent()==null,"host-only admission");
owner=false;
must(host.invite("1",[1])==null,"host owns real standard contract");
owner=true;
must(host.invite("1",[1,2,3])==null && host.invite("1",[2,1])==null &&
     host.invite("01",[1])==null,"bounds and reserved one slot for guest");
local offer=host.invite("42",[1,3]);
must(offer=="ARO1;seed=5;town=17;contract=19;offer=42;host=1,3","real host invitation");
must(host.takeHostConsent()==null && host.seeVote("party_B",offer)==false &&
     !guest.seeInvite("party_B",offer) && !make("party_B","91").seeInvite("party_A",offer),
     "invitation is not consent and different contract rejected");
must(guest.seeInvite("party_A",offer) && guest.takeHostConsent()==null &&
     host.takeHostConsent()==null && !guest.seeInvite("party_A",offer),"read-only guest offer");
must(guest.vote(true,[])==null && guest.vote(true,[1,2])==null,
     "three native standard slots across both companies");
collars=false;
must(guest.vote(true,[2])==null,"guest must validate own native collars");
collars=true;
local agreed=guest.vote(true,[2]);
must(agreed=="ARA1;seed=5;town=17;contract=19;offer=42;host=1,3;vote=accept;guest=2","explicit guest action");
must(!host.seeVote("party_A",agreed) &&
     !host.seeVote("party_B","ARA1;seed=5;town=17;contract=19;offer=41;host=1,3;vote=accept;guest=2") &&
     !host.seeVote("party_B",agreed+";extra=1") && host.takeHostConsent()==null,
     "forged role, nonce, and trailing data cannot admit");
must(host.seeVote("party_B",agreed) && guest.takeHostConsent()==null,"authenticated vote accepted only by host");
local permit=host.takeHostConsent();
must(permit!=null && permit.Host.len()==2 && permit.Guest.len()==1 && permit.Nonce=="42" &&
     host.takeHostConsent()==null && !host.seeVote("party_B",agreed),"one-shot admission evidence");
host=make("party_A");guest=make("party_B");
offer=host.invite("43",[1]);
must(guest.seeInvite("party_A",offer),"decline fixture offer");
local declined=guest.vote(false,[]);
must(host.seeVote("party_B",declined) && host.m.Status=="DECLINED" &&
     host.takeHostConsent()==null && guest.vote(true,[2])==null,"explicit refusal is terminal");
host=make("party_A");guest=make("party_B");
offer=host.invite("44",[1]);must(guest.seeInvite("party_A",offer),"expiry fixture");
agreed=guest.vote(true,[1,2]);now+=31.0;
must(!host.seeVote("party_B",agreed) && host.takeHostConsent()==null,"stale vote denied");
host=make("party_A");guest=make("party_B");
offer=host.invite("45",[1]);must(guest.seeInvite("party_A",offer),"roster proof fixture");
agreed=guest.vote(true,[1]);remoteCollars=false;
must(!host.seeVote("party_B",agreed) && host.takeHostConsent()==null,"no unconfirmed remote roster");
remoteCollars=true;
host=make("party_A");guest=make("party_B");
offer=host.invite("46",[1]);must(guest.seeInvite("party_A",offer),"link fixture");
agreed=guest.vote(true,[1]);
must(host.seeVote("party_B",agreed),"vote before disconnect");
live=false;
must(host.takeHostConsent()==null && host.m.Status=="BLOCKED","network loss after vote cannot start battle");
live=true;
must(host.takeHostConsent()==null,"lost offer cannot be replayed after reconnect");
print("BB_STANDARD_ARENA_CONSENT_GATE=PASS host_owned_invite explicit_guest_vote decline timeout replay roster_link_gate no_native_start\n");
